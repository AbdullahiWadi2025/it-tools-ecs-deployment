module "vpc" {
  source = "./modules/vpc"
}

module "ecr" {
  source = "./modules/ecr"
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