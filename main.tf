terraform {
  required_version = ">= 0.14.3"
}

provider "aws" {
  region = "eu-central-1"
}

resource "tls_private_key" "mke4" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "aws_key_pair" "cluster-key" {
  key_name   = format("%s_key", var.cluster_name)
  public_key = tls_private_key.mke4.public_key_openssh
}

resource "local_file" "aws_private_pem" {
  file_permission = "600"
  filename        = format("%s/%s", path.module, "aws_private.pem")
  content         = tls_private_key.mke4.private_key_pem
}

resource "aws_security_group" "cluster_allow_ssh" {
  name        = format("%s-allow-ssh", var.cluster_name)
  description = "Allow ssh inbound traffic and MKE 4k ports"

  ingress {
    description = "SSH from VPC"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Kubernetes API server
  ingress {
    description = "Kubernetes API"
    from_port   = 6443
    to_port     = 6443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Controller join API
  ingress {
    description = "Controller join API"
    from_port   = 9443
    to_port     = 9443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Ingress Controller HTTPS port (node port)
  ingress {
    description = "Ingress Controller HTTPS"
    from_port   = 33001
    to_port     = 33001
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Ingress Controller HTTP port (node port)
  ingress {
    description = "Ingress Controller HTTP"
    from_port   = 30080
    to_port     = 30080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow all traffic within the security group (node-to-node communication)
  ingress {
    description = "All traffic within cluster"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    self        = true
  }

  # etcd client communication
  ingress {
    description = "etcd client"
    from_port   = 2379
    to_port     = 2380
    protocol    = "tcp"
    self        = true
  }

  # kubelet API
  ingress {
    description = "kubelet API"
    from_port   = 10250
    to_port     = 10250
    protocol    = "tcp"
    self        = true
  }

  # NodePort Services
  ingress {
    description = "NodePort Services"
    from_port   = 32768
    to_port     = 35535
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = format("%s-allow-ssh", var.cluster_name)
  }
}

data "aws_ami" "ubuntu" {
  most_recent = true

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }

  owners = ["099720109477"]
}

locals {
  mke_tmpl = {
    apiVersion = "mke.mirantis.com/v1alpha1"
    kind       = "MkeConfig"
    metadata = {
      name      = "mke"
      namespace = "mke"
    }
    spec = {
      airgap = {
        enabled = false
      }
      apiServer = {
        audit = {
          enabled   = false
          logPath   = "/var/log/k0s/audit/mke4_audit.log"
          maxAge    = 30
          maxBackup = 10
          maxSize   = 10
        }
        encryptionProvider = "/var/lib/k0s/encryption.cfg"
        eventRateLimit = {
          enabled = false
        }
        requestTimeout   = "1m0s"
        externalAddress  = aws_lb.mke4_nlb.dns_name
      }
      authentication = {
        expiry = {}
        ldap = { enabled = false }
        oidc = { enabled = false }
        saml = { enabled = false }
      }
      backup = {
        enabled = true
        scheduled_backup = { enabled = false }
        storage_provider = {
          external_options = {}
          in_cluster_options = {
            admin_credentials_secret = "minio-credentials"
            enable_ui               = true
          }
          type = "InCluster"
        }
      }
      cloudProvider = {
        enabled  = true
        provider = "aws"
      }
      controllerManager = {
        terminatedPodGCThreshold = 12500
      }
      devicePlugins = {
        nvidiaGPU = {
          enabled = false
          mig     = {}
        }
      }
      dns = {
        lameduck = {}
      }
      etcd = {}
      hosts = [
        for host in concat(aws_instance.cluster-controller, aws_instance.cluster-workers) : {
          role = host.tags["Role"]
          ssh = {
            address = host.public_ip
            keyPath = "./aws_private.pem"
            port    = 22
            user    = "ubuntu"
          }
        }
      ]
      ingressController = {
        affinity = {
          nodeAffinity = {}
        }
        enabled            = true
        enableLoadBalancer = true
        extraArgs = {
          defaultSslCertificate = "mke/mke-ingress.tls"
          enableSslPassthrough  = false
          httpPort              = 80
          httpsPort             = 443
        }
        nodePorts    = {}
        ports        = {}
        replicaCount = 2
      }
      kubelet = {
        eventRecordQPS = 50
        managerKubeReserved = {
          cpu               = "250m"
          ephemeral-storage = "4Gi"
          memory            = "2Gi"
        }
        maxPods               = 110
        podPidsLimit          = -1
        podsPerCore           = 0
        protectKernelDefaults = false
        seccompDefault        = false
        workerKubeReserved = {
          cpu               = "50m"
          ephemeral-storage = "500Mi"
          memory            = "300Mi"
        }
      }
      license = {
        token = ""
      }
      monitoring = {
        enableCAdvisor = false
        enableGrafana  = true
        enableOpscare  = false
        grafana = {
          ingress = {
            enabled = false
          }
        }
        prometheus = {}
      }
      network = {
        cplb = {
          disabled = true
        }
        kubeProxy = {
          iptables = {
            minSyncPeriod = "0s"
            syncPeriod    = "0s"
          }
          ipvs = {
            minSyncPeriod = "0s"
            syncPeriod    = "0s"
            tcpFinTimeout = "0s"
            tcpTimeout    = "0s"
            udpTimeout    = "0s"
          }
          metricsBindAddress = "0.0.0.0:10249"
          mode               = "iptables"
          nftables = {
            minSyncPeriod = "0s"
            syncPeriod    = "0s"
          }
        }
        multus = {
          enabled = false
        }
        nllb = {
          disabled = true
        }
        nodePortRange = "32768-35535"
        providers = [
          {
            enabled     = true
            extraConfig = {
              cidrV4         = "192.168.0.0/16"
              linuxDataplane = "Iptables"
              loglevel       = "Info"
            }
            provider = "calico"
          },
          {
            enabled  = false
            provider = "custom"
          },
          {
            enabled     = false
            extraConfig = {
              cidrV4 = "192.168.0.0/16"
              v      = "5"
            }
            provider = "kuberouter"
          },
          {
            enabled     = false
            extraConfig = {
              "ipam.operator.clusterPoolIPv4PodCIDRList" = "192.168.0.0/16"
              routingMode                                 = "tunnel"
              tunnelProtocol                              = "vxlan"
            }
            provider = "cilium"
          }
        ]
        serviceCIDR = "10.96.0.0/16"
      }
      policyController = {
        opaGatekeeper = {
          enabled = false
        }
      }
      registries = {
        chartRegistry = {
          url = "oci://registry.mirantis.com/mke"
        }
        imageRegistry = {
          url = "registry.mirantis.com/mke"
        }
      }
      scheduler = {}
      tracking = {
        enabled = false
      }
      version = "v4.1.0"
    }
  }
}

resource "local_file" "mke4_yaml" {
  filename = "${path.module}/mke4.yaml"
  content  = replace(yamlencode(local.mke_tmpl), "/((?:^|\n)[\\s-]*)\"([\\w-]+)\":/", "$1$2:")
}