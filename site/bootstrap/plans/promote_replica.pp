# Promote a replica to a standalone primary
#
# @param replica replica certname
# @param primary old primary certname; defaults to the primary in the replica's ENC
# @param postgres_version PostgreSQL major version
# @param force promote even if the primary still answers
plan bootstrap::promote_replica (
  Stdlib::Fqdn $replica,
  Optional[Stdlib::Fqdn] $primary = undef,
  String $postgres_version        = '17',
  Boolean $force                  = false,
) {
  $layout = run_plan('bootstrap::topology', server => $replica)
  $new    = $layout['self']

  # Rerunning on an already promoted, standalone server is a no-op; on a primary with a replica it would orphan it.
  $standalone = $layout['primary'] == $new and $layout['replica'] =~ Undef
  unless $layout['replica'] == $new or $standalone {
    fail_plan("${new} is not the replica in its HA layout")
  }
  $old = $primary ? {
    undef   => $standalone ? { true => undef, default => $layout['primary'] },
    default => $primary,
  }
  $target  = get_target($new)
  $bindir  = "/usr/pgsql-${postgres_version}/bin"
  $datadir = "/var/lib/pgsql/${postgres_version}/data"
  $psql    = "runuser -u postgres -- ${bindir}/psql -tAc"

  if $old and !$force {
    $probe = run_command("timeout 5 bash -c '</dev/tcp/${old}/8140'", $target, '_catch_errors' => true)
    if $probe.ok {
      fail_plan("${old} still answers on 8140; stop it or pass force=true")
    }
  }

  $recovery = run_command("${psql} 'SELECT pg_is_in_recovery()'", $target).first['stdout'].strip
  if $recovery == 't' {
    run_command("runuser -u postgres -- ${bindir}/pg_ctl promote -w -D ${datadir}", $target)
  }

  run_plan('bootstrap::set_topology', target => $target, primary => $new)

  run_command("/opt/puppetlabs/bin/puppet config set server_list ${new} --section main", $target)
  run_plan('bootstrap::run_agent', target => $target)

  if $old {
    $now = Timestamp().strftime('%Y-%m-%dT%H:%M:%S.%LZ', 'UTC')
    $cmd = stdlib::to_json({ 'certname' => $old, 'producer_timestamp' => $now })
    run_command("curl -sSf -X POST -H 'Content-Type: application/json' -d '${cmd}' 'http://localhost:8080/pdb/cmd/v1?command=deactivate_node&version=3&certname=${old}'", $target)
  }

  out::message("${new} promoted; add a replica with bootstrap::add_replica")
}
