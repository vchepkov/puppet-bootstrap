# Read the HA layout from a server's ENC
#
# @param server server to read; defaults to the one running the plan
# @return self, primary and replica certnames; replica is undef when standalone
plan bootstrap::topology (
  Optional[Stdlib::Fqdn] $server = undef,
) {
  $target = $server ? { undef => get_target('localhost'), default => get_target($server) }
  $self   = pick($server, run_command('hostname -f', $target).first['stdout'].strip)
  $ruby   = [
    "t = YAML.safe_load(%x(/usr/local/bin/puppet-enc ${self})).dig('parameters', 'ha_topology') || {}",
    "puts t['primary'].to_s, t['replica'].to_s",
  ].join('; ')
  $out = run_command("/opt/puppetlabs/puppet/bin/ruby -ryaml -e \"${ruby}\"", $target).first['stdout'].split("\n")

  if $out[0] =~ Undef or $out[0].empty {
    fail_plan("no ha_topology in the ENC on ${self}")
  }
  $replica = $out[1] ? {
    /./     => $out[1],
    default => undef,
  }
  return({ 'self' => $self, 'primary' => $out[0], 'replica' => $replica })
}
