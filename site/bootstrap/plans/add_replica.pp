# Prepare the primary for a new (rebuilt) replica, which then joins on provisioning
#
# @param primary current primary certname
# @param replica replica certname
# @param replica_ip replica address
# @param postgres_version PostgreSQL major version
plan bootstrap::add_replica (
  Stdlib::Fqdn $primary,
  Stdlib::Fqdn $replica,
  Stdlib::IP::Address::V4::Nosubnet $replica_ip,
  String $postgres_version = '17',
) {
  if $primary == $replica {
    fail_plan('primary and replica must differ')
  }

  $target = get_target($primary)
  $psql   = "runuser -u postgres -- /usr/pgsql-${postgres_version}/bin/psql -tAc"
  $ca     = '/etc/puppetlabs/puppetserver/ca'

  $recovery = run_command("${psql} 'SELECT pg_is_in_recovery()'", $target).first['stdout'].strip
  if $recovery != 'f' {
    fail_plan("${primary} PostgreSQL is in recovery; promote it first")
  }
  run_command("test -f ${ca}/ca_key.pem", $target)

  $probe = run_command("timeout 5 bash -c '</dev/tcp/${replica}/8140'", $target, '_catch_errors' => true)
  if $probe.ok {
    fail_plan("${replica} answers on 8140; destroy it before adding it back")
  }

  # The rebuilt node and its admins request new certs under the same names.
  $short = $replica.split('\.')[0]
  $clean = '/opt/puppetlabs/bin/puppetserver ca clean --certname'
  run_command("cd ${ca}/signed && for c in ${replica}.pem *.${short}.mcollective.pem; do [ -f \"\$c\" ] && ${clean} \"\${c%.pem}\"; done; true", $target)

  run_plan('bootstrap::set_topology', target => $target, primary => $primary, replica => $replica, replica_ip => $replica_ip)
  run_plan('bootstrap::run_agent', target => $target)

  out::message("${primary} ready; provision ${replica} against it (HA_JOIN=${primary} for vagrant)")
}
