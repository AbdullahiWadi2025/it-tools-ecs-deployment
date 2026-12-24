module "vpc" {
  source = "./modules/vpc"

  vpc_cidr = "10.0.0.0/16"

  availability_zones = [
    "us-west-1a",
    "us-west-1c"
  ]

  public_subnet_cidrs = [
    "10.0.1.0/24",
    "10.0.2.0/24"
  ]

  private_subnet_cidrs = [
    "10.0.3.0/24",
    "10.0.4.0/24"
  ]
}

module "ecr" {
  source = "./modules/ecr"

  repository_name = "it-tools-frontend"
}

module "alb" {
  source = "./modules/alb"

  vpc_id = module.vpc.vpc_id

  subnet_ids = module.vpc.public_subnet_ids

  container_port = var.container_port

  certificate_arn = module.acm.certificate_arn
}

module "ecs" {
  source = "./modules/ecs"

  vpc_id = module.vpc.vpc_id

  subnet_ids = module.vpc.private_subnet_ids

  container_image = "${module.ecr.repository_url}:latest"

  container_port = var.container_port

  target_group_arn = module.alb.target_group_arn

  alb_security_group_id = module.alb.alb_security_group_id
}

module "acm" {
  source = "./modules/acm"

  domain_name = "tm.awstutorpro.com"
}