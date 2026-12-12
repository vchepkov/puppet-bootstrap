# Configure MCO access
class bootstrap::mco (
  Array[String] $admins = [],
) {
  include bootstrap::ha

  # The CA signs a certname once, so replica admins need their own client certname.
  $suffix = $bootstrap::ha::role ? {
    'replica' => ".${trusted['hostname']}",
    default   => '',
  }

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

  $profile_ensure = $suffix ? { '' => 'absent', default => 'file' }

  file { '/etc/profile.d/choria-certname.sh':
    ensure  => $profile_ensure,
    owner   => 'root',
    group   => 'root',
    mode    => '0644',
    content => epp("${module_name}/choria-certname.sh.epp", { admins => $admins, suffix => $suffix }),
  }
}
