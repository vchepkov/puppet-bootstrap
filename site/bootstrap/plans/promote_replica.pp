# Promote the HA replica to a standalone primary
#
# @param replica replica certname
# @param primary old primary certname
# @param postgres_version PostgreSQL major version
# @param force promote even if the primary still answers
plan bootstrap::promote_replica (
  Stdlib::Fqdn $replica    = 'replica.localdomain',
  Stdlib::Fqdn $primary    = 'primary.localdomain',
  String $postgres_version = '17',
  Boolean $force           = false,
) {
  $target  = get_target($replica)
  $bindir  = "/usr/pgsql-${postgres_version}/bin"
  $datadir = "/var/lib/pgsql/${postgres_version}/data"
  $psql    = "runuser -u postgres -- ${bindir}/psql -tAc"

  unless $force {
    $probe = run_command("timeout 5 bash -c '</dev/tcp/${primary}/8140'", $target, '_catch_errors' => true)
    if $probe.ok {
      fail_plan("${primary} still answers on 8140; stop it or pass force=true")
    }
  }

  $recovery = run_command("${psql} 'SELECT pg_is_in_recovery()'", $target).first['stdout'].strip
  if $recovery == 't' {
    run_command("runuser -u postgres -- ${bindir}/pg_ctl promote -w -D ${datadir}", $target)
  }

  run_plan('bootstrap::set_topology', target => $target, primary => $replica)

  run_command("/opt/puppetlabs/bin/puppet config set server_list ${replica} --section main", $target)
  run_plan('bootstrap::run_agent', target => $target)

  $now = Timestamp().strftime('%Y-%m-%dT%H:%M:%S.%LZ', 'UTC')
  $cmd = stdlib::to_json({ 'certname' => $primary, 'producer_timestamp' => $now })
  run_command("curl -sSf -X POST -H 'Content-Type: application/json' -d '${cmd}' 'http://localhost:8080/pdb/cmd/v1?command=deactivate_node&version=3&certname=${primary}'", $target)

  out::message("${replica} promoted; add a replica with bootstrap::add_replica")
}
