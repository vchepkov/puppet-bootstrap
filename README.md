Bootstrap Puppet Server
  - puppetserver
  - hiera 5 with hiera-eyaml
  - puppetdb
  - puppetboard
  - choria/mcollective
  - openbolt (choria transport)

High availability
  - 'vagrant up', then 'vagrant up replica' (primary must be running)
  - agents fail over via server_list; replica PuppetDB reads a streaming standby
  - server roles come from an ENC (/usr/local/bin/puppet-enc) keyed by certname;
    nodes.yaml is managed, local.d/*.yaml holds host-local state
  - promote replica (as vagrant on replica, primary down):
      bolt plan run bootstrap::promote_replica
  - the replica's CA copy lags up to one agent run; certs signed since then are missing
  - keep the old primary down after promotion; rejoining it is manual
