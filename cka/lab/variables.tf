variable "aws_profile" {
  description = "AWS CLI profile for local runs. Leave null in CI (credentials come from the environment)."
  type        = string
  default     = null
}

variable "aws_region" {
  description = "AWS region for the lab."
  type        = string
  default     = "ap-south-2"
}

variable "allowed_ssh_cidr" {
  description = "Your public IP in CIDR form, e.g. 203.0.113.10/32 (curl -s ifconfig.me)."
  type        = string

  validation {
    condition     = can(cidrhost(var.allowed_ssh_cidr, 0)) && var.allowed_ssh_cidr != "0.0.0.0/0"
    error_message = "Must be a valid CIDR and not 0.0.0.0/0."
  }
}

variable "key_name" {
  description = "Existing EC2 key pair in the lab region (private key at ~/.ssh/<key_name>.pem)."
  type        = string
  default     = "linux101"
}

variable "k8s_minor" {
  description = "Kubernetes minor version for kubeadm/kubelet/kubectl packages. Use one below the exam version (e.g. 1.36) to practise upgrades."
  type        = string
  default     = "1.37"

  validation {
    condition     = can(regex("^1\\.[0-9]+$", var.k8s_minor))
    error_message = "Use the form 1.NN, e.g. 1.37."
  }
}

variable "instance_type" {
  description = "EC2 instance type for all nodes (kubeadm requires 2 vCPU on the control plane)."
  type        = string
  default     = "t3.medium"
}

variable "worker_count" {
  description = "Number of worker nodes."
  type        = number
  default     = 2
}

variable "spot_mode" {
  description = "Which nodes run as one-time spot instances: none, workers, or all. Spot can be reclaimed with 2 min notice."
  type        = string
  default     = "none"

  validation {
    condition     = contains(["none", "workers", "all"], var.spot_mode)
    error_message = "spot_mode must be none, workers, or all."
  }
}
