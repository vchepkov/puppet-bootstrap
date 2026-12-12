# Configure OpenBolt with the choria transport for MCO admins
class bootstrap::bolt (
  String $package = 'openbolt',
  String $environment = 'production',
) {
  require bootstrap::mco

  package { 'openbolt':
    ensure => installed,
    name   => $package,
  }

  $bootstrap::mco::admins.each | $user | {
    $home = "/home/${user}"

    $inventory = {
      'config'  => {
        'transport' => 'choria',
        'choria'    => {
          'puppet-environment'   => $environment,
          # shell pushes task files from the controller; bolt_tasks needs them deployed on the server
          'task-agent'           => 'shell',
          'command-timeout'      => 1800,
          'mcollective-certname' => "${user}${bootstrap::mco::suffix}.mcollective",
        },
      },
      'targets' => [{ '_plugin' => 'puppetdb', 'query' => 'nodes[certname] {}' }],
    }

    # bolt_tasks agents download task files from the server, so read the same modules
    $project = {
      'log'        => { 'bolt-debug.log' => 'disable' },
      'modulepath' => [
        "${settings::environmentpath}/${environment}/modules",
        "${settings::environmentpath}/${environment}/site",
        '/etc/puppetlabs/code/modules',
        '/opt/puppetlabs/puppet/modules',
      ],
      'puppetdb'   => {
        'server_urls' => ['http://localhost:8080'],
        'cacert'      => "${home}/.puppetlabs/etc/puppet/ssl/certs/ca.pem",
      },
    }

    file { ["${home}/.puppetlabs", "${home}/.puppetlabs/bolt"]:
      ensure => directory,
      owner  => $user,
      group  => $user,
      mode   => '0755',
    }

    file { "${home}/.puppetlabs/bolt/bolt-project.yaml":
      ensure  => file,
      owner   => $user,
      group   => $user,
      mode    => '0644',
      content => stdlib::to_yaml($project),
    }

    file { "${home}/.puppetlabs/bolt/inventory.yaml":
      ensure  => file,
      owner   => $user,
      group   => $user,
      mode    => '0644',
      content => stdlib::to_yaml($inventory),
    }
  }
}
