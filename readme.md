# MKE4 with Cilium and AWS Integration

This repository provides an automated Terraform-based installation of **MKE4k**, along with AWS integrations such as:
- **AWS Cloud Controller Manager**
- **AWS EBS CSI Driver**
- **AWS EBS StorageClass**

By using this Terraform setup, you can quickly deploy a **MKE4** cluster on AWS with cloud provider integration and persistent storage via **EBS**.

---

## Prerequisites
Before proceeding with the installation, ensure you have the following:

- An AWS account with required IAM permissions.
- Terraform (`>=0.14.3`) installed.
- `kubectl` installed and configured.
- `k0sctl` installed for root cluster configuration management.
- `mkectl` installed for mke cluster configuration management.


---

## 🚀 Automated Installation with Terraform
The entire deployment, including AWS EC2 instances, security groups, key pairs, and MKE configuration, is managed via Terraform.

### 1. Initialize Terraform
```bash
terraform init
```

### 2. Apply Terraform Configuration
```bash
terraform apply -auto-approve
```

### 3. Deploy MKE4k Cluster with mkectl
```bash
mkectl apply --file mke4.yaml
```

The kubeconfig file for `kubectl` will be create it `~/.mke/mke.kubeconf`.

---

## Terraform Details
This Terraform configuration does the following:
- Creates an **AWS Key Pair** for SSH access.
- Generates a **TLS private key** for authentication.
- Provisions **EC2 instances** for controllers and workers.
- Configures **AWS Security Groups** to allow necessary traffic.
- Deploys **MKE4k** with external cloud provider integration.

### **Example Terraform Configuration**
The Terraform module includes:
- **Key Pair Management**: Creates an SSH key pair and saves the private key locally.
- **Security Group Setup**: Allows SSH access and required network traffic.
- **Dynamic MKE4k Cluster Configuration**: Generates the MKE4k configuration dynamically.
- **Storage Setup**: Configures AWS EBS StorageClass for persistent storage.

---

## Verification
After installation, verify the components:
```sh
kubectl --kubeconfig ~/.mke/mke.kubeconf get nodes
kubectl --kubeconfig ~/.mke/mke.kubeconf get pods -n kube-system
kubectl --kubeconfig ~/.mke/mke.kubeconf get storageclass
```

---

## Contributing
Contributions are welcome! To contribute:
1. Fork this repository.
2. Create a new branch (`feature/your-feature-name`).
3. Commit your changes (`git commit -m 'Add new feature'`).
4. Push to your branch (`git push origin feature/your-feature-name`).
5. Open a pull request.

For major changes, please open an issue first to discuss your ideas.

---

## License
This project is open-source and available under the **Apache 2.0**.