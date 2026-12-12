# Write the HA layout to a server's ENC local state
#
# @param target server whose ENC gets the layout
# @param primary primary certname
# @param replica replica certname; none makes the primary standalone
# @param replica_ip replica address
plan bootstrap::set_topology (
  Target $target,
  Stdlib::Fqdn $primary,
  Optional[Stdlib::Fqdn] $replica                         = undef,
  Optional[Stdlib::IP::Address::V4::Nosubnet] $replica_ip = undef,
) {
  # Explicit nulls stop the ENC deep merge from keeping keys persisted in nodes.yaml.
  $layout = { 'primary' => $primary, 'replica' => $replica, 'replica_ip' => $replica_ip }
  $file   = '/etc/puppetlabs/enc/local.d/topology.yaml'

  write_file(stdlib::to_yaml({ 'defaults' => { 'parameters' => { 'ha_topology' => $layout } } }), $file, $target)
  # file_transfer creates it 0600 root; puppetserver runs the ENC as puppet.
  run_command("chmod 0644 ${file}; rm -f /etc/puppetlabs/enc/local.d/ha_promoted.yaml", $target)
}
