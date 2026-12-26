variable "region" { default = "ap-south-1" }
variable "name" { default = "capstone" }
variable "k8s_version" { default = "1.36" }
variable "instance_type" { default = "t3.large" }
variable "key_name" { description = "Existing EC2 key pair name" }
variable "my_ip_cidr" { description = "Your public IP, e.g. 1.2.3.4/32" }
