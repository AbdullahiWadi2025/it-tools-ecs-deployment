module "vpc" {
  source = "./modules/vpc"
}

module "ecr" {
  source = "./modules/ecr"
}

module "ecs" {
  source = "./modules/ecs"

  vpc_id = module.vpc.vpc_id

  subnet_ids = module.vpc.public_subnet_ids

  container_image = "${module.ecr.repository_url}:latest"

  container_port = var.container_port
}