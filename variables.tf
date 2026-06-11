variable "aws_region" {
  description = "AWS region where all resources will be deployed"
  type        = string
}

variable "prefix" {
  description = "Prefix used for constructing all resource names"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type used in Blue and Green launch templates"
  type        = string
}

variable "asg_min_size" {
  description = "Minimum number of instances in each Auto Scaling group"
  type        = number
}

variable "asg_max_size" {
  description = "Maximum number of instances in each Auto Scaling group"
  type        = number
}

variable "asg_desired_capacity" {
  description = "Desired number of instances in each Auto Scaling group"
  type        = number
}

variable "blue_weight" {
  description = "Traffic weight assigned to the Blue environment target group for weighted routing"
  type        = number
}

variable "green_weight" {
  description = "Traffic weight assigned to the Green environment target group for weighted routing"
  type        = number
}

variable "tags" {
  description = "Common tags applied to all created resources"
  type        = map(string)
}
