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
    the layout (ha_topology) persists in nodes.yaml, plans override it in local.d/topology.yaml
  - the replica's CA copy lags up to one agent run; certs signed since then are missing
  - a failed primary is never repaired, only destroyed and rebuilt
  - add_replica waits until the new replica is in sync (bootstrap::ha_synced)
  - recovery, as vagrant on the server named in each step:
      1. replica: bolt plan run bootstrap::promote_replica
      2. replica: bolt plan run bootstrap::add_replica primary=replica.localdomain
           replica=primary.localdomain
         host: vagrant destroy -f primary; HA_JOIN=replica.localdomain vagrant up primary
      HA is back, with roles swapped; to restore the names:
      3. host: vagrant destroy -f replica
         primary: bolt plan run bootstrap::promote_replica replica=primary.localdomain
           primary=replica.localdomain
      4. primary: bolt plan run bootstrap::add_replica primary=primary.localdomain
           replica=replica.localdomain
         host: vagrant up replica
