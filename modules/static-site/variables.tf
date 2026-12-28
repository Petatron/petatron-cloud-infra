variable "name" {
  description = "Short name of the site and environment, such as petatron-staging. Used in resource names."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}$", var.name))
    error_message = "Use 2-31 lowercase letters, digits or hyphens, starting with a letter."
  }
}

variable "domain_ready" {
  description = "Off: serve on the *.cloudfront.net address. On: attach the hostnames, certificate and DNS records."
  type        = bool
  default     = false
}

variable "hostname" {
  description = "Primary hostname, such as staging.petatron.com."
  type        = string
}

variable "redirect_hostnames" {
  description = "Other hostnames that answer with a permanent redirect to the primary one."
  type        = list(string)
  default     = []
}

variable "zone_id" {
  description = "Route 53 zone for the hostnames. Required when domain_ready is on."
  type        = string
  default     = null

  validation {
    condition     = !var.domain_ready || var.zone_id != null
    error_message = "zone_id is required when domain_ready is on."
  }
}

variable "certificate_arn" {
  description = "Validated ACM certificate in us-east-1. Required when domain_ready is on."
  type        = string
  default     = null

  validation {
    condition     = !var.domain_ready || var.certificate_arn != null
    error_message = "certificate_arn is required when domain_ready is on."
  }
}

variable "noindex" {
  description = "Tell search engines not to index this environment."
  type        = bool
  default     = false
}

variable "hsts_max_age" {
  description = "Seconds browsers must keep using HTTPS. Start short; raise once the site has settled."
  type        = number
  default     = 300
}

variable "content_security_policy" {
  description = "Content-Security-Policy sent with every page."
  type        = string
  default     = "default-src 'self'; img-src 'self' data:; style-src 'self' 'unsafe-inline'; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'; upgrade-insecure-requests"
}

variable "rate_limit" {
  description = "Requests one IP address may make in 5 minutes before it is blocked."
  type        = number
  default     = 1000
}

variable "deploy_subject" {
  description = "Exact GitHub OIDC subject allowed to publish, including the environment."
  type        = string
}

variable "deploy_permissions_boundary_arn" {
  description = "Boundary policy the bootstrap stack requires on every deploy role."
  type        = string
}

variable "github_oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider."
  type        = string
}
