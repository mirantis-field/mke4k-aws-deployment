# Load Balancer Outputs
output "load_balancer_dns_name" {
  description = "DNS name of the MKE 4k load balancer"
  value       = aws_lb.mke4_nlb.dns_name
}

output "load_balancer_zone_id" {
  description = "Zone ID of the load balancer for Route53 records"
  value       = aws_lb.mke4_nlb.zone_id
}

# Cluster Access Information
output "kubernetes_api_endpoint" {
  description = "Kubernetes API endpoint through load balancer"
  value       = "https://${aws_lb.mke4_nlb.dns_name}:6443"
}

output "mke_dashboard_endpoint" {
  description = "MKE Dashboard endpoint through load balancer"
  value       = "https://${aws_lb.mke4_nlb.dns_name}"
}

output "controller_join_endpoint" {
  description = "Controller join API endpoint"
  value       = "https://${aws_lb.mke4_nlb.dns_name}:9443"
}

# Instance Information
output "controller_instances" {
  description = "Controller instance information"
  value = [
    for instance in aws_instance.cluster-controller : {
      id         = instance.id
      public_ip  = instance.public_ip
      private_ip = instance.private_ip
    }
  ]
}

output "worker_instances" {
  description = "Worker instance information"
  value = [
    for instance in aws_instance.cluster-workers : {
      id         = instance.id
      public_ip  = instance.public_ip
      private_ip = instance.private_ip
    }
  ]
} 