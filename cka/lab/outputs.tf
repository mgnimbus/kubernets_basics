output "public_ips" {
  description = "Public IP per node."
  value       = { for k, v in aws_instance.node : k => v.public_ip }
}

output "private_ips" {
  description = "Private IP per node."
  value       = { for k, v in aws_instance.node : k => v.private_ip }
}

output "ssh_cp" {
  description = "SSH command for the control plane."
  value       = "ssh -i ~/.ssh/${var.key_name}.pem ubuntu@${aws_instance.node["cp"].public_ip}"
}

output "spot_mode" {
  description = "Which nodes are spot instances."
  value       = var.spot_mode
}
