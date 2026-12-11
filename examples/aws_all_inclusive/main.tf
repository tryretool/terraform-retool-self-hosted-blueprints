locals {
  prefix      = "retool-prod"
  aws_profile = "retool"
  region      = "us-west-2"
  tags        = {}
  domain_name = "retool.mydomain.com" # Replace with your actual customer domain

  # user-ingress defaults to HTTP-only until you delegate DNS and flip this on for ACM + HTTPS.
  # Retool must use matching cookie settings: secure cookies require HTTPS to the browser.
  enable_user_ingress_https = false
}

module "vpc" {
  source  = "tryretool/self-hosted-blueprints/retool//modules/aws-vpc"
  version = "~> 0.5"

  prefix = local.prefix
}

module "eks" {
  source  = "tryretool/self-hosted-blueprints/retool//modules/aws-eks"
  version = "~> 0.5"

  prefix = local.prefix
  region = local.region
  vpc    = module.vpc.outputs
}

module "db-main" {
  source  = "tryretool/self-hosted-blueprints/retool//modules/aws-database"
  version = "~> 0.5"

  prefix     = local.prefix
  db_purpose = "main"

  instance_class        = "db.t3.medium"
  allocated_storage     = 20
  max_allocated_storage = 200
  multi_az              = true

  vpc = module.vpc.outputs
  eks = module.eks.outputs
}

module "retool-services" {
  source  = "tryretool/self-hosted-blueprints/retool//modules/aws-retool-services"
  version = "~> 0.5"

  prefix = local.prefix
  region = local.region
  eks    = module.eks.outputs
  db     = module.db-main.outputs

  enable_agent_sandbox = true
  enable_rr_s3         = true
  license_key          = "MY-LICENSE-KEY"

  depends_on = [module.eks]
}

module "retool" {
  source  = "tryretool/self-hosted-blueprints/retool//modules/retool-helm"
  version = "~> 0.5"

  retool_helm_name = "retool"
  # AUTOUPDATE: retool-chart 6.x.x
  retool_helm_chart_version = "6.14.5"

  db              = module.db-main.outputs
  retool_services = module.retool-services.outputs
  domain_name     = local.domain_name
  https_enabled   = local.enable_user_ingress_https

  retool_helm_extra_values = [yamlencode({
    image = {
      # AUTOUPDATE: retool-image 4.x.x-stable
      tag = "4.86.3-stable"
    }
    podDisruptionBudget = {
      maxUnavailable = 1
    }
  })]

  depends_on = [module.retool-services]
}

module "user-ingress" {
  source  = "tryretool/self-hosted-blueprints/retool//modules/aws-user-ingress"
  version = "~> 0.5"

  domain_name           = local.domain_name
  enable_https_listener = local.enable_user_ingress_https

  # Place the TargetGroupBinding in the same namespace as the Retool Service.
  retool_services = module.retool-services.outputs

  vpc = module.vpc.outputs
  eks = module.eks.outputs

  depends_on = [module.retool-services, module.retool]
}

output "modules" {
  sensitive = true # just to quiet the apply output
  value = {
    vpc             = module.vpc
    eks             = module.eks
    db-main         = module.db-main
    retool-services = module.retool-services
    user-ingress    = module.user-ingress
    retool          = module.retool
  }
}
