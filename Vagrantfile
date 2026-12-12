# -*- mode: ruby -*-
# vi: set ft=ruby :

Vagrant.require_version ">= 2.0.0"

# All Vagrant configuration is done below. The "2" in Vagrant.configure
# configures the configuration version (we support older styles for
# backwards compatibility). Please don't change it unless you know what
# you're doing.
Vagrant.configure(2) do |config|
  # The most common configuration options are documented and commented below.
  # For a complete reference, please see the online documentation at
  # https://docs.vagrantup.com.

  config.vagrant.plugins = "vagrant-hosts"

  vagrant_branch = ENV['PUPPET_ENV'] || 'production'

  # Rebuilt server joining the given server as replica (see bootstrap::add_replica)
  ha_join = ENV['HA_JOIN']

  join = lambda do |server|
    <<-SHELL
      /opt/puppetlabs/bin/puppet config set server #{server} --section main
      /opt/puppetlabs/bin/puppet config set environment #{vagrant_branch} --section agent
      for i in 1 2 3; do
        /opt/puppetlabs/bin/puppet agent -t --waitforcert 30
        rc=$?
        [ $rc -eq 0 ] && break
      done
      /opt/puppetlabs/bin/puppet resource service puppet ensure=running enable=true
    SHELL
  end

  config.vm.box = "almalinux/9"
  # Preview catalog replacing HCP Vagrant; URL may change (AlmaLinux/cloud-images#376).
  config.vm.box_url = "https://almalinux-cloud.s3.us-east-1.amazonaws.com/vagrant/almalinux/9"

  config.vm.synced_folder ".", "/vagrant", SharedFoldersEnableSymlinksCreate: false

  config.vm.provider :virtualbox do |vb|
    vb.auto_nat_dns_proxy = false
    vb.default_nic_type = "virtio"
    vb.customize ["modifyvm", :id, "--natdnsproxy1", "off"]
    vb.customize ["modifyvm", :id, "--natdnshostresolver1", "off"]
    vb.customize ["modifyvm", :id, "--audio-enabled", "off"]
  end

  config.vm.provision :shell, inline: <<-SHELL
      systemctl restart rsyslog
      systemctl mask firewalld
      systemctl stop firewalld
      dnf -y install https://yum.voxpupuli.org/openvox9-release-el-9.noarch.rpm
      dnf -y install openvox-agent
      dnf -y install git-core glibc-langpack-en
  SHELL

  config.vm.provision :hosts do |h|
    h.add_localhost_hostnames = false
    h.add_host '192.168.56.20', ['primary.localdomain', 'primary']
    h.add_host '192.168.56.21', ['replica.localdomain', 'replica']
  end

  # Primary
  config.vm.define "primary", primary: true do |primary|
    primary.vm.hostname = "primary.localdomain"
    primary.vm.network "private_network", ip: "192.168.56.20"
    primary.vm.network "forwarded_port", guest: 80,   host: 8000

    primary.vm.provider "virtualbox" do |vb|
      vb.name   = "primary"
      vb.memory = "4096"
      vb.cpus   = "2"
    end

    primary.vm.provision "shell", run: "once", env: {"PUPPET_ENV" => vagrant_branch}, inline: ha_join ? join.call(ha_join) : <<-SHELL
      rm -rf /tmp/modules

      /opt/puppetlabs/bin/puppet module install \
      --environment production --modulepath=/tmp/modules \
      puppet/r10k

      /opt/puppetlabs/bin/puppet apply \
      --environment production --modulepath=/tmp/modules \
      -e "class { 'r10k': remote => 'https://github.com/vchepkov/puppet-bootstrap.git' }"

      /opt/puppetlabs/bin/puppet apply \
      --environment production --modulepath=/tmp/modules \
      -e "file_line { 'mco': path=>'/root/.bashrc', line=>'alias mco=\\'sudo -u vagrant USER=vagrant /opt/puppetlabs/puppet/bin/mco\\''}"

      /vagrant/bin/bootstrap.sh

      /opt/puppetlabs/bin/puppet resource service puppet ensure=running enable=true
    SHELL
  end

  # Replica; requires the primary (or HA_JOIN server) to be up
  config.vm.define "replica", autostart: false do |replica|
    replica.vm.hostname = "replica.localdomain"
    replica.vm.network "private_network", ip: "192.168.56.21"
    replica.vm.network "forwarded_port", guest: 80, host: 8001

    replica.vm.provider "virtualbox" do |vb|
      vb.name   = "replica"
      vb.memory = "4096"
      vb.cpus   = "2"
    end

    replica.vm.provision "shell", run: "once", inline: join.call(ha_join || 'primary.localdomain')
  end
end
