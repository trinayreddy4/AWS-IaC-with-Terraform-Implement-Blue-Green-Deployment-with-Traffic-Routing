locals {
  lb_name        = "${var.prefix}-lb"
  blue_tg_name   = "${var.prefix}-blue-tg"
  green_tg_name  = "${var.prefix}-green-tg"
  blue_lt_name   = "${var.prefix}-blue-template"
  green_lt_name  = "${var.prefix}-green-template"
  blue_asg_name  = "${var.prefix}-blue-asg"
  green_asg_name = "${var.prefix}-green-asg"
}

# ─── Data Sources ────────────────────────────────────────────────────────────────

data "aws_vpc" "main" {
  filter {
    name   = "tag:Name"
    values = ["${var.prefix}-vpc"]
  }
}

data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.main.id]
  }
  filter {
    name   = "tag:Name"
    values = ["${var.prefix}-public-subnet1", "${var.prefix}-public-subnet2"]
  }
}

data "aws_security_group" "ssh" {
  filter {
    name   = "tag:Name"
    values = ["${var.prefix}-sg-ssh"]
  }
}

data "aws_security_group" "http" {
  filter {
    name   = "tag:Name"
    values = ["${var.prefix}-sg-http"]
  }
}

data "aws_security_group" "lb" {
  filter {
    name   = "tag:Name"
    values = ["${var.prefix}-sg-lb"]
  }
}

data "aws_ami" "amazon_linux" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-hvm-*-x86_64-gp2"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

# ─── Target Groups ───────────────────────────────────────────────────────────────

resource "aws_lb_target_group" "blue" {
  name     = local.blue_tg_name
  port     = 80
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.main.id

  health_check {
    path                = "/"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  tags = merge(var.tags, {
    Name = local.blue_tg_name
  })
}

resource "aws_lb_target_group" "green" {
  name     = local.green_tg_name
  port     = 80
  protocol = "HTTP"
  vpc_id   = data.aws_vpc.main.id

  health_check {
    path                = "/"
    protocol            = "HTTP"
    matcher             = "200"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  tags = merge(var.tags, {
    Name = local.green_tg_name
  })
}

# ─── Application Load Balancer ───────────────────────────────────────────────────

resource "aws_lb" "main" {
  name               = local.lb_name
  internal           = false
  load_balancer_type = "application"
  security_groups    = [data.aws_security_group.lb.id]
  subnets            = data.aws_subnets.public.ids

  tags = merge(var.tags, {
    Name = local.lb_name
  })
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.main.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "forward"
    forward {
      target_group {
        arn    = aws_lb_target_group.blue.arn
        weight = var.blue_weight
      }
      target_group {
        arn    = aws_lb_target_group.green.arn
        weight = var.green_weight
      }
      stickiness {
        enabled  = false
        duration = 1
      }
    }
  }

  tags = merge(var.tags, {
    Name = "${local.lb_name}-listener"
  })
}

# ─── Launch Templates ────────────────────────────────────────────────────────────

resource "aws_launch_template" "blue" {
  name          = local.blue_lt_name
  image_id      = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type

  user_data = base64encode(<<-EOF
    #!/bin/bash
    yum update -y
    yum install -y httpd
    systemctl start httpd
    systemctl enable httpd
    echo "<h1>Blue Environment</h1>" > /var/www/html/index.html
    EOF
  )

  vpc_security_group_ids = [
    data.aws_security_group.ssh.id,
    data.aws_security_group.http.id,
  ]

  tag_specifications {
    resource_type = "instance"
    tags = merge(var.tags, {
      Name = "${var.prefix}-blue-instance"
    })
  }

  tags = merge(var.tags, {
    Name = local.blue_lt_name
  })
}

resource "aws_launch_template" "green" {
  name          = local.green_lt_name
  image_id      = data.aws_ami.amazon_linux.id
  instance_type = var.instance_type

  user_data = base64encode(<<-EOF
    #!/bin/bash
    yum update -y
    yum install -y httpd
    systemctl start httpd
    systemctl enable httpd
    echo "<h1>Green Environment</h1>" > /var/www/html/index.html
    EOF
  )

  vpc_security_group_ids = [
    data.aws_security_group.ssh.id,
    data.aws_security_group.http.id,
  ]

  tag_specifications {
    resource_type = "instance"
    tags = merge(var.tags, {
      Name = "${var.prefix}-green-instance"
    })
  }

  tags = merge(var.tags, {
    Name = local.green_lt_name
  })
}

# ─── Auto Scaling Groups ─────────────────────────────────────────────────────────

resource "aws_autoscaling_group" "blue" {
  name                = local.blue_asg_name
  vpc_zone_identifier = data.aws_subnets.public.ids
  min_size            = var.asg_min_size
  max_size            = var.asg_max_size
  desired_capacity    = var.asg_desired_capacity
  target_group_arns   = [aws_lb_target_group.blue.arn]
  health_check_type   = "ELB"

  launch_template {
    id      = aws_launch_template.blue.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = local.blue_asg_name
    propagate_at_launch = true
  }

  dynamic "tag" {
    for_each = var.tags
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }
}

resource "aws_autoscaling_group" "green" {
  name                = local.green_asg_name
  vpc_zone_identifier = data.aws_subnets.public.ids
  min_size            = var.asg_min_size
  max_size            = var.asg_max_size
  desired_capacity    = var.asg_desired_capacity
  target_group_arns   = [aws_lb_target_group.green.arn]
  health_check_type   = "ELB"

  launch_template {
    id      = aws_launch_template.green.id
    version = "$Latest"
  }

  tag {
    key                 = "Name"
    value               = local.green_asg_name
    propagate_at_launch = true
  }

  dynamic "tag" {
    for_each = var.tags
    content {
      key                 = tag.key
      value               = tag.value
      propagate_at_launch = true
    }
  }
}
