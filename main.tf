# -------------------------------------------------
# 1. Redes
# -------------------------------------------------
module "network" {
  source   = "git::https://github.com/donato-marcos/terraform-libvirt-network.git?ref=v1.1.0"
  networks = var.networks
}

# -------------------------------------------------
# 2. Volumes (todos os discos de todas as VMs)
# -------------------------------------------------
module "volume" {
  source          = "git::https://github.com/donato-marcos/terraform-libvirt-volume.git?ref=v1.0.0"
  vms             = var.vms
  image_directory = var.image_directory
  storage_pool    = var.storage_pool

  depends_on = [module.network]
}

# -------------------------------------------------
# 3. Cloud-init (Linux, Talos e VyOS)
# -------------------------------------------------
locals {
  cloudinit_vms = {
    for name, vm in var.vms : name => vm
    if vm.os_type == "linux" || vm.os_type == "vyos" || vm.os_type == "talos"
  }

  cloudinit_input = {
    for name, vm in local.cloudinit_vms : name => {
      os_type              = vm.os_type
      hostname             = name
      ssh_public           = var.ssh_public
      networks             = vm.networks
      talos_machine_config = vm.os_type == "talos" ? null : null
    }
  }
}

module "cloudinit" {
  source       = "git::https://github.com/donato-marcos/terraform-libvirt-cloudinit.git?ref=v1.1.0"
  vms          = local.cloudinit_input
  storage_pool = var.storage_pool
  template_dir = var.template_dir

  depends_on = [module.volume]
}

# -------------------------------------------------
# 4. Domínios Linux e VyOS
# -------------------------------------------------
locals {
  linux_vyos_vms = {
    for name, vm in var.vms : name => vm
    if vm.os_type == "linux" || vm.os_type == "vyos"
  }
}

module "domain_linux" {
  source                = "git::https://github.com/donato-marcos/terraform-libvirt-domain-linux.git?ref=v1.1.0"
  vms                   = local.linux_vyos_vms
  networks_map          = module.network.networks
  volumes_map           = module.volume.volumes
  cloudinit_volumes_map = module.cloudinit.cloudinit_volumes
  storage_pool          = var.storage_pool

  depends_on = [module.cloudinit]
}

# -------------------------------------------------
# 5. Domínios Talos
# -------------------------------------------------
locals {
  talos_vms = {
    for name, vm in var.vms : name => vm
    if vm.os_type == "talos"
  }
}

module "domain_talos" {
  source                = "git::https://github.com/donato-marcos/terraform-libvirt-domain-talos.git?ref=v1.0.0"
  vms                   = local.talos_vms
  networks_map          = module.network.networks
  volumes_map           = module.volume.volumes
  cloudinit_volumes_map = module.cloudinit.cloudinit_volumes
  storage_pool          = var.storage_pool

  depends_on = [module.cloudinit]
}

# -------------------------------------------------
# 6. Domínios Windows
# -------------------------------------------------
locals {
  windows_vms = {
    for name, vm in var.vms : name => vm
    if vm.os_type == "windows"
  }
}

module "domain_win" {
  source       = "git::https://github.com/donato-marcos/terraform-libvirt-domain-windows.git?ref=v1.1.0"
  vms          = local.windows_vms
  networks_map = module.network.networks
  volumes_map  = module.volume.volumes
  storage_pool = var.storage_pool

  depends_on = [module.volume]
}