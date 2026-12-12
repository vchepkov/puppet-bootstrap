# Check that the replica streams from the primary and mirrors its CA and code
#
# @param primary primary certname; defaults to the ENC of the server running the plan
# @param replica replica certname; same default
# @param postgres_version PostgreSQL major version
# @param max_lag_bytes replication lag still counted as in sync
# @param timeout seconds to keep polling until in sync; 0 checks once
# @return names of the failing checks; empty when in sync
plan bootstrap::ha_synced (
  Optional[Stdlib::Fqdn] $primary = undef,
  Optional[Stdlib::Fqdn] $replica = undef,
  String $postgres_version        = '17',
  Integer[0] $max_lag_bytes       = 16777216,
  Integer[0] $timeout             = 0,
) {
  $layout = ($primary and $replica) ? { true => {}, default => run_plan('bootstrap::topology') }
  $pri    = pick($primary, $layout['primary'])
  $rep    = $replica ? { undef => $layout['replica'], default => $replica }
  if $rep =~ Undef {
    fail_plan("${pri} has no replica")
  }
  $args = {
    'primary'          => $pri,
    'replica'          => $rep,
    'postgres_version' => $postgres_version,
    'max_lag_bytes'    => $max_lag_bytes,
  }
  if $timeout == 0 {
    $failed = run_plan('bootstrap::ha_check', $args)
    unless $failed.empty {
      out::message("${rep} not in sync: ${failed.join(', ')}")
    }
    return $failed
  }

  $interval = 30
  $synced = ctrl::do_until('limit' => $timeout / $interval + 1, 'interval' => $interval) || {
    $f = run_plan('bootstrap::ha_check', $args)
    unless $f.empty {
      out::message("${rep} not in sync: ${f.join(', ')}")
    }
    # The replica mirrors the CA on its agent runs; one is needed after its own admin certs get signed.
    if $f == ['CA and code mirrored'] {
      run_plan('bootstrap::run_agent', target => get_target($rep), '_catch_errors' => true)
    }
    $f.empty
  }
  unless $synced {
    fail_plan("${rep} did not sync within ${timeout}s")
  }
  return []
}
