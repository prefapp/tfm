terraform {
  # Validations of one variable reference other variables (for example, a monitor that references a
  # monitor group by its key), which needs Terraform 1.9 or later.
  required_version = ">= 1.10.0"

  required_providers {
    uptimerobot = {
      source = "uptimerobot/uptimerobot"
      # 2.0.0 was briefly published and then removed by the provider maintainers: stay on 1.x.
      version = ">= 1.15.0, < 2.0.0"
    }
  }
}
