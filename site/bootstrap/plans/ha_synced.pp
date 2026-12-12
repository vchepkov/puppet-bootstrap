# Check that the replica streams from the primary and mirrors its CA and code
#
# @param primary primary certname
# @param replica replica certname
# @param postgres_version PostgreSQL major version
# @param max_lag_bytes replication lag still counted as in sync
# @return names of the failing checks; empty when in sync
plan bootstrap::ha_synced (
  Stdlib::Fqdn $primary,
  Stdlib::Fqdn $replica,
  String $postgres_version = '17',
  Integer[0] $max_lag_bytes = 16777216,
) {
  $p = get_target($primary)
  $r = get_target($replica)

  $lag  = "pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn) <= ${max_lag_bytes}"
  $sql  = "SELECT count(*) FROM pg_stat_replication WHERE state = 'streaming' AND ${lag}"
  $psql = "runuser -u postgres -- /usr/pgsql-${postgres_version}/bin/psql -tAc"
  $pg   = run_command("${psql} \"${sql}\"", $p, '_catch_errors' => true).first

  # CA files plus the code version and failures of the last agent run.
  $ca      = '/etc/puppetlabs/puppetserver/ca'
  $summary = '/opt/puppetlabs/puppet/public/last_run_summary.yaml'
  $ruby    = "s = YAML.load_file('${summary}'); puts s.dig('version', 'config'), s.dig('resources', 'failed')"
  $state   = "cd ${ca} && sha256sum serial inventory.txt ca_crl.pem && /opt/puppetlabs/puppet/bin/ruby -ryaml -e \"${ruby}\""
  $res     = run_command($state, [$p, $r], '_catch_errors' => true)

  $failed = {
    'replication streaming' => !($pg.ok and $pg['stdout'].strip == '1'),
    'replica reachable'     => !$res.ok,
    'CA and code mirrored'  => !$res.ok or $res.find($primary)['stdout'] != $res.find($replica)['stdout'],
  }.filter |$k, $v| { $v }.keys

  unless $failed.empty {
    out::message("${replica} not in sync: ${failed.join(', ')}")
  }
  return $failed
}
