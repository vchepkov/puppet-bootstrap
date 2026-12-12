# Configure MCO access
class bootstrap::mco (
  Array[String] $admins = [],
) {
  # The CA signs a certname once and servers swap roles, so each server needs its own client certname.
  $suffix = ".${trusted['hostname']}"

  $admins.each | $user | {
    $certname = "${user}${suffix}.mcollective"

    exec { "request mco certificate for ${user}":
      command     => "/usr/bin/choria enroll --certname=${certname}",
      cwd         => '/',
      creates     => "/home/${user}/.puppetlabs/etc/puppet/ssl/certs/${certname}.pem",
      user        => $user,
      environment => ["HOME=/home/${user}", "USER=${user}"],
      require     => Class['mcollective_choria'],
    }
  }

  file { '/etc/profile.d/choria-certname.sh':
    ensure  => file,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp("${module_name}/choria-certname.sh.epp", { admins => $admins, suffix => $suffix }),
  }
}
