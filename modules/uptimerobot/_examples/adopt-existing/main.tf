# Adopting objects that already exist in UptimeRobot, created in the dashboard or through the API.
#
# 1. Find the IDs (the read-only API key is enough):
#      curl -s -H "Authorization: Bearer $UPTIMEROBOT_API_KEY" https://api.uptimerobot.com/v3/monitors
#    and likewise /v3/monitor-groups, /v3/integrations, /v3/maintenance-windows, /v3/psps and
#    /v3/user/alert-contacts.
# 2. Describe every object in the module inputs under the key you want it to have, and add one import block
#    per object, targeting the address inside the module.
# 3. Run `terraform plan`. It must only show imports. Adjust the inputs until it shows no other change, then
#    apply. The import blocks can be removed after the apply.
#
# An attribute left unset is not managed, so it is safe to start with a minimal description of each object
# and add attributes later: the provider keeps the remote values of the attributes that are not set.

terraform {
  required_providers {
    uptimerobot = {
      source  = "uptimerobot/uptimerobot"
      version = ">= 1.15.0, < 2.0.0"
    }
  }
}

provider "uptimerobot" {}

module "uptimerobot" {
  source = "../.."

  monitor_groups = {
    production = { name = "Production" }
  }

  alert_contacts = {
    oncall = { name = "On-call", type = "email", value = "oncall@example.com" }
  }

  monitors = {
    website = {
      name     = "Website"
      type     = "HTTP"
      url      = "https://www.example.com"
      interval = 300
      group    = "production"
      assigned_alert_contacts = [
        { alert_contact = "oncall" },
        # A Pro SMS contact cannot be managed by Terraform: reference it by its ID.
        { alert_contact_id = "7654321" },
      ]
    }
  }

  psps = {
    public = { name = "Example status", monitors = ["website"] }
  }
}

import {
  to = module.uptimerobot.uptimerobot_monitor_group.this["production"]
  id = "123456"
}

import {
  to = module.uptimerobot.uptimerobot_alert_contact.this["oncall"]
  id = "234567"
}

import {
  to = module.uptimerobot.uptimerobot_monitor.this["website"]
  id = "800123456"
}

import {
  to = module.uptimerobot.uptimerobot_psp.this["public"]
  id = "345678"
}

# Announcements are imported with "<psp_id>:<announcement_id>":
#
# import {
#   to = module.uptimerobot.uptimerobot_psp_announcement.this["maintenance"]
#   id = "345678:456789"
# }
