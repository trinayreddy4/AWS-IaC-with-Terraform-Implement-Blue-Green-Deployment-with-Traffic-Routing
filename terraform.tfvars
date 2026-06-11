aws_region = "eu-west-1"
prefix     = "cmtr-meqw5pg3"

instance_type        = "t2.micro"
asg_min_size         = 1
asg_max_size         = 2
asg_desired_capacity = 1

blue_weight  = 100
green_weight = 0

tags = {
  Project   = "blue-green-deployment"
  ManagedBy = "terraform"
}
