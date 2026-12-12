# Write the HA layout to a server's ENC local state
#
# @param target server whose ENC gets the layout
# @param primary primary certname
# @param replica replica certname; none makes the primary standalone
plan bootstrap::set_topology (
  Target $target,
  Stdlib::Fqdn $primary,
  Optional[Stdlib::Fqdn] $replica = undef,
) {
  # An explicit null stops the ENC deep merge from keeping a replica persisted in nodes.yaml.
  $layout = { 'primary' => $primary, 'replica' => $replica }
  $file   = '/etc/puppetlabs/enc/local.d/topology.yaml'

  write_file(stdlib::to_yaml({ 'defaults' => { 'parameters' => { 'ha_topology' => $layout } } }), $file, $target)
  # file_transfer creates it 0600 root; puppetserver runs the ENC as puppet.
  run_command("chmod 0644 ${file}; rm -f /etc/puppetlabs/enc/local.d/ha_promoted.yaml", $target)
}
