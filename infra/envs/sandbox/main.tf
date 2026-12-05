locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 2)
  public_cidrs = [cidrsubnet(var.vpc_cidr, 8, 0), cidrsubnet(var.vpc_cidr, 8, 1)]
  app_cidrs = [cidrsubnet(var.vpc_cidr, 8, 10), cidrsubnet(var.vpc_cidr, 8, 11)]
  db_cidrs = [cidrsubnet(var.vpc_cidr, 8, 20), cidrsubnet(var.vpc_cidr, 8, 21)]
  name = "poscrm-${var.environment}"
  bucket_name = "${var.s3_bucket_prefix}-${data.aws_caller_identity.current.account_id}"
}

resource "aws_vpc" "main" {
  cidr_block = var.vpc_cidr
  enable_dns_support = true
  enable_dns_hostnames = true
  tags = { Name = "${local.name}-vpc" }
}
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
}
resource "aws_subnet" "public" {
  count = 2
  vpc_id = aws_vpc.main.id
  availability_zone = local.azs[count.index]
  cidr_block = local.public_cidrs[count.index]
  map_public_ip_on_launch = true
  tags = { Name = "${local.name}-public-${count.index + 1}" }
}
resource "aws_subnet" "app" {
  count = 2
  vpc_id = aws_vpc.main.id
  availability_zone = local.azs[count.index]
  cidr_block = local.app_cidrs[count.index]
  tags = { Name = "${local.name}-app-private-${count.index + 1}" }
}
resource "aws_subnet" "db" {
  count = 2
  vpc_id = aws_vpc.main.id
  availability_zone = local.azs[count.index]
  cidr_block = local.db_cidrs[count.index]
  tags = { Name = "${local.name}-db-private-${count.index + 1}" }
}
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
}
resource "aws_route" "public_default" {
  route_table_id = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id = aws_internet_gateway.main.id
}
resource "aws_route_table_association" "public" {
  count = 2
  subnet_id = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}
resource "aws_eip" "nat" {
  domain = "vpc"
}
resource "aws_nat_gateway" "main" {
  allocation_id = aws_eip.nat.id
  subnet_id = aws_subnet.public[0].id
  depends_on = [aws_internet_gateway.main]
}
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
}
resource "aws_route" "private_default" {
  route_table_id = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id = aws_nat_gateway.main.id
}
resource "aws_route_table_association" "app" {
  count = 2
  subnet_id = aws_subnet.app[count.index].id
  route_table_id = aws_route_table.private.id
}
resource "aws_route_table_association" "db" {
  count = 2
  subnet_id = aws_subnet.db[count.index].id
  route_table_id = aws_route_table.private.id
}
resource "aws_vpc_endpoint" "s3" {
  vpc_id = aws_vpc.main.id
  service_name = "com.amazonaws.${var.aws_region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids = [aws_route_table.private.id]
}

resource "aws_security_group" "alb" {
  name = "${local.name}-alb-sg"
  vpc_id = aws_vpc.main.id
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
resource "aws_security_group" "pos" {
  name = "${local.name}-pos-sg"
  vpc_id = aws_vpc.main.id
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
resource "aws_security_group" "crm" {
  name = "${local.name}-crm-sg"
  vpc_id = aws_vpc.main.id
  ingress {
    from_port = 80
    to_port = 80
    protocol = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}
resource "aws_security_group" "rms_db" {
  name = "${local.name}-rms-db-sg"
  vpc_id = aws_vpc.main.id
  ingress {
    from_port = 5432
    to_port = 5432
    protocol = "tcp"
    security_groups = [aws_security_group.pos.id]
  }
}
resource "aws_security_group" "crm_db" {
  name = "${local.name}-crm-db-sg"
  vpc_id = aws_vpc.main.id
  ingress {
    from_port = 5432
    to_port = 5432
    protocol = "tcp"
    security_groups = [aws_security_group.crm.id]
  }
}

resource "aws_lb" "app" {
  name = "${local.name}-alb"
  internal = false
  load_balancer_type = "application"
  security_groups = [aws_security_group.alb.id]
  subnets = aws_subnet.public[*].id
}
resource "aws_lb_target_group" "pos" {
  name = "${local.name}-pos-tg"
  port = 80
  protocol = "HTTP"
  vpc_id = aws_vpc.main.id
  health_check {
    path = "/healthz.php"
    matcher = "200"
    interval = 30
    healthy_threshold = 2
    unhealthy_threshold = 5
  }
}
resource "aws_lb_target_group" "crm" {
  name = "${local.name}-crm-tg"
  port = 80
  protocol = "HTTP"
  vpc_id = aws_vpc.main.id
  health_check {
    path = "/healthz.php"
    matcher = "200"
    interval = 30
    healthy_threshold = 2
    unhealthy_threshold = 5
  }
}
resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.app.arn
  port = 80
  protocol = "HTTP"
  default_action {
    type = "forward"
    target_group_arn = aws_lb_target_group.pos.arn
  }
}
resource "aws_lb_listener_rule" "crm" {
  listener_arn = aws_lb_listener.http.arn
  priority = 10
  action {
    type = "forward"
    target_group_arn = aws_lb_target_group.crm.arn
  }
  condition {
    path_pattern { values = ["/crm/*"] }
  }
}
resource "aws_lb_listener_rule" "pos" {
  listener_arn = aws_lb_listener.http.arn
  priority = 20
  action {
    type = "forward"
    target_group_arn = aws_lb_target_group.pos.arn
  }
  condition {
    path_pattern { values = ["/pos/*", "/rms/*"] }
  }
}

resource "aws_db_subnet_group" "main" {
  name = "${local.name}-db-subnets"
  subnet_ids = aws_subnet.db[*].id
}
resource "random_password" "rms" {
  length = 24
  special = false
}
resource "random_password" "crm" {
  length = 24
  special = false
}
resource "aws_db_instance" "rms" {
  identifier = "${local.name}-rms-db"
  engine = "postgres"
  instance_class = "db.t3.micro"
  allocated_storage = 20
  max_allocated_storage = 50
  storage_type = "gp3"
  storage_encrypted = true
  db_name = var.rms_db_name
  username = var.db_username
  password = random_password.rms.result
  port = 5432
  multi_az = false
  publicly_accessible = false
  db_subnet_group_name = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.rms_db.id]
  backup_retention_period = 1
  deletion_protection = false
  skip_final_snapshot = true
}
resource "aws_db_instance" "crm" {
  identifier = "${local.name}-crm-db"
  engine = "postgres"
  instance_class = "db.t3.micro"
  allocated_storage = 20
  max_allocated_storage = 50
  storage_type = "gp3"
  storage_encrypted = true
  db_name = var.crm_db_name
  username = var.db_username
  password = random_password.crm.result
  port = 5432
  multi_az = false
  publicly_accessible = false
  db_subnet_group_name = aws_db_subnet_group.main.name
  vpc_security_group_ids = [aws_security_group.crm_db.id]
  backup_retention_period = 1
  deletion_protection = false
  skip_final_snapshot = true
}
resource "aws_secretsmanager_secret" "rms" {
  name = "${local.name}/rms/database"
}
resource "aws_secretsmanager_secret_version" "rms" {
  secret_id = aws_secretsmanager_secret.rms.id
  secret_string = jsonencode({ host = aws_db_instance.rms.address, port = 5432, username = var.db_username, password = random_password.rms.result, dbname = var.rms_db_name })
}
resource "aws_secretsmanager_secret" "crm" {
  name = "${local.name}/crm/database"
}
resource "aws_secretsmanager_secret_version" "crm" {
  secret_id = aws_secretsmanager_secret.crm.id
  secret_string = jsonencode({ host = aws_db_instance.crm.address, port = 5432, username = var.db_username, password = random_password.crm.result, dbname = var.crm_db_name })
}

resource "aws_launch_template" "pos" {
  name_prefix = "${local.name}-pos-"
  image_id = data.aws_ssm_parameter.al2023_ami.value
  instance_type = var.ec2_instance_type
  iam_instance_profile { name = data.aws_iam_instance_profile.lab.name }
  vpc_security_group_ids = [aws_security_group.pos.id]
  user_data = base64encode(templatefile("../../templates/app-user-data.sh.tftpl", {
    region = var.aws_region
    bucket = local.bucket_name
    artifact_key = var.app_artifact_key
    secret_arn = aws_secretsmanager_secret.rms.arn
    schema_key = var.schema_key
    app_role = "POS"
  }))
  metadata_options { http_tokens = "required" }
  depends_on = [aws_secretsmanager_secret_version.rms, aws_db_instance.rms]
  tag_specifications {
    resource_type = "instance"
    tags = { Name = "${local.name}-pos" }
  }
}
resource "aws_launch_template" "crm" {
  name_prefix = "${local.name}-crm-"
  image_id = data.aws_ssm_parameter.al2023_ami.value
  instance_type = var.ec2_instance_type
  iam_instance_profile { name = data.aws_iam_instance_profile.lab.name }
  vpc_security_group_ids = [aws_security_group.crm.id]
  user_data = base64encode(templatefile("../../templates/app-user-data.sh.tftpl", {
    region = var.aws_region
    bucket = local.bucket_name
    artifact_key = var.app_artifact_key
    secret_arn = aws_secretsmanager_secret.crm.arn
    schema_key = var.schema_key
    app_role = "CRM"
  }))
  metadata_options { http_tokens = "required" }
  depends_on = [aws_secretsmanager_secret_version.crm, aws_db_instance.crm]
  tag_specifications {
    resource_type = "instance"
    tags = { Name = "${local.name}-crm" }
  }
}
resource "aws_autoscaling_group" "pos" {
  name = "${local.name}-pos-asg"
  min_size = var.asg_min_size
  max_size = var.asg_max_size
  desired_capacity = var.asg_desired_capacity
  vpc_zone_identifier = aws_subnet.app[*].id
  target_group_arns = [aws_lb_target_group.pos.arn]
  health_check_type = "ELB"
  health_check_grace_period = 900
  launch_template {
    id = aws_launch_template.pos.id
    version = "$Latest"
  }
  depends_on = [aws_lb_listener.http]
}
resource "aws_autoscaling_group" "crm" {
  name = "${local.name}-crm-asg"
  min_size = var.asg_min_size
  max_size = var.asg_max_size
  desired_capacity = var.asg_desired_capacity
  vpc_zone_identifier = aws_subnet.app[*].id
  target_group_arns = [aws_lb_target_group.crm.arn]
  health_check_type = "ELB"
  health_check_grace_period = 900
  launch_template {
    id = aws_launch_template.crm.id
    version = "$Latest"
  }
  depends_on = [aws_lb_listener.http]
}
