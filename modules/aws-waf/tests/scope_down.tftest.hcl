# Tests for rate_based scope_down_statement rendering and validation.
# Run from the module directory: terraform init && terraform test  (or: tofu init && tofu test)
# Works with both Terraform and OpenTofu: it does not use `override_during` (unsupported by OpenTofu).
# The AWS provider is mocked, so no credentials are needed. Runs that assert the
# IP set ARN use `command = apply` (against the mock) because the ARN is unknown at plan time.
mock_provider "aws" {
  mock_resource "aws_wafv2_ip_set" {
    defaults = {
      arn = "arn:aws:wafv2:eu-west-1:123456789012:regional/ipset/trusted-monitoring/mock"
    }
  }
}

variables {
  name        = "test-waf"
  description = "Scope-down tests"
  ip_sets = {
    "trusted-monitoring" = {
      description = "Trusted monitoring host"
      addresses   = ["192.0.2.10/32"]
    }
  }
}

run "and_with_not_byte_match_and_not_ip_set" {
  command = apply

  variables {
    custom_rules = [
      {
        name     = "rate-limit-per-ip"
        priority = 20
        action   = "block"
        action_block_custom_response = {
          response_code    = 429
          response_headers = [{ name = "Retry-After", value = "300" }]
        }
        statement = {
          rate_based = {
            limit              = 2000
            aggregate_key_type = "IP"
            scope_down_statement = {
              and = {
                statements = [
                  {
                    not = {
                      byte_match = {
                        positional_constraint = "STARTS_WITH"
                        search_string         = "bearer example_live_"
                        field_to_match        = { single_header = { name = "authorization" } }
                        text_transformation   = [{ priority = 0, type = "LOWERCASE" }]
                      }
                    }
                  },
                  {
                    not = {
                      ip_set_reference = { ip_set_key = "trusted-monitoring" }
                    }
                  }
                ]
              }
            }
          }
        }
      }
    ]
  }

  assert {
    condition     = length(one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-per-ip"]).statement[0].rate_based_statement[0].scope_down_statement[0].and_statement) == 1
    error_message = "Expected one and_statement in the scope-down."
  }

  assert {
    condition     = length(one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-per-ip"]).statement[0].rate_based_statement[0].scope_down_statement[0].and_statement[0].statement) == 2
    error_message = "Expected two statements inside the and_statement."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-per-ip"]).statement[0].rate_based_statement[0].scope_down_statement[0].and_statement[0].statement[0].not_statement[0].statement[0].byte_match_statement[0].field_to_match[0].single_header[0].name == "authorization"
    error_message = "Expected the first and item to be a not byte_match on the authorization header."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-per-ip"]).statement[0].rate_based_statement[0].scope_down_statement[0].and_statement[0].statement[0].not_statement[0].statement[0].byte_match_statement[0].search_string == "bearer example_live_"
    error_message = "Expected the byte_match search_string to be rendered."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-per-ip"]).statement[0].rate_based_statement[0].scope_down_statement[0].and_statement[0].statement[1].not_statement[0].statement[0].ip_set_reference_statement[0].arn == "arn:aws:wafv2:eu-west-1:123456789012:regional/ipset/trusted-monitoring/mock"
    error_message = "Expected the second and item to be a not ip_set_reference resolved from ip_set_key."
  }

  assert {
    condition     = length(one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-per-ip"]).statement[0].rate_based_statement[0].scope_down_statement[0].not_statement) == 0
    error_message = "Expected no top-level not_statement in the scope-down."
  }
}

run "or_with_direct_leaves" {
  command = apply

  variables {
    custom_rules = [
      {
        name     = "rate-limit-or"
        priority = 21
        action   = "block"
        statement = {
          rate_based = {
            limit = 500
            scope_down_statement = {
              or = {
                statements = [
                  { geo_match = { country_codes = ["ES", "PT"] } },
                  { ip_set_reference = { ip_set_key = "trusted-monitoring" } },
                  { ip_set_reference = { ip_set_arn = "arn:aws:wafv2:eu-west-1:123456789012:regional/ipset/external/abc" } },
                  {
                    byte_match = {
                      positional_constraint = "STARTS_WITH"
                      search_string         = "/login"
                      field_to_match        = { uri_path = {} }
                      text_transformation   = [{ priority = 0, type = "NONE" }]
                    }
                  },
                  { label_match = { scope = "LABEL", key = "awswaf:managed:aws:bot-control:bot:verified" } }
                ]
              }
            }
          }
        }
      }
    ]
  }

  assert {
    condition     = length(one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-or"]).statement[0].rate_based_statement[0].scope_down_statement[0].or_statement[0].statement) == 5
    error_message = "Expected five statements inside the or_statement."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-or"]).statement[0].rate_based_statement[0].scope_down_statement[0].or_statement[0].statement[0].geo_match_statement[0].country_codes == tolist(["ES", "PT"])
    error_message = "Expected a geo_match leaf."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-or"]).statement[0].rate_based_statement[0].scope_down_statement[0].or_statement[0].statement[1].ip_set_reference_statement[0].arn == "arn:aws:wafv2:eu-west-1:123456789012:regional/ipset/trusted-monitoring/mock"
    error_message = "Expected ip_set_key to resolve to the module-created IP set."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-or"]).statement[0].rate_based_statement[0].scope_down_statement[0].or_statement[0].statement[2].ip_set_reference_statement[0].arn == "arn:aws:wafv2:eu-west-1:123456789012:regional/ipset/external/abc"
    error_message = "Expected ip_set_arn to be used as is."
  }

  assert {
    condition     = length(one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-or"]).statement[0].rate_based_statement[0].scope_down_statement[0].or_statement[0].statement[3].byte_match_statement[0].field_to_match[0].uri_path) == 1
    error_message = "Expected a byte_match leaf on uri_path."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-or"]).statement[0].rate_based_statement[0].scope_down_statement[0].or_statement[0].statement[4].label_match_statement[0].key == "awswaf:managed:aws:bot-control:bot:verified"
    error_message = "Expected a label_match leaf."
  }
}

run "not_leaves_inside_or" {
  command = plan

  variables {
    custom_rules = [
      {
        name     = "rate-limit-or-not"
        priority = 22
        action   = "block"
        statement = {
          rate_based = {
            limit = 500
            scope_down_statement = {
              or = {
                statements = [
                  { not = { ip_set_reference = { ip_set_arn = "arn:aws:wafv2:eu-west-1:123456789012:regional/ipset/external/abc" } } },
                  { not = { geo_match = { country_codes = ["US"] } } },
                  { not = { label_match = { scope = "NAMESPACE", key = "custom:trusted:" } } }
                ]
              }
            }
          }
        }
      }
    ]
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-or-not"]).statement[0].rate_based_statement[0].scope_down_statement[0].or_statement[0].statement[0].not_statement[0].statement[0].ip_set_reference_statement[0].arn == "arn:aws:wafv2:eu-west-1:123456789012:regional/ipset/external/abc"
    error_message = "Expected ip_set_arn inside not to be used as is."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-or-not"]).statement[0].rate_based_statement[0].scope_down_statement[0].or_statement[0].statement[1].not_statement[0].statement[0].geo_match_statement[0].country_codes == tolist(["US"])
    error_message = "Expected a not geo_match leaf."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "rate-limit-or-not"]).statement[0].rate_based_statement[0].scope_down_statement[0].or_statement[0].statement[2].not_statement[0].statement[0].label_match_statement[0].scope == "NAMESPACE"
    error_message = "Expected a not label_match leaf."
  }
}

run "existing_single_condition_forms_unchanged" {
  command = apply

  variables {
    custom_rules = [
      {
        name      = "sd-geo"
        priority  = 30
        action    = "block"
        statement = { rate_based = { limit = 100, scope_down_statement = { geo_match = { country_codes = ["ES"] } } } }
      },
      {
        name      = "sd-ipset"
        priority  = 31
        action    = "block"
        statement = { rate_based = { limit = 100, scope_down_statement = { ip_set_reference = { ip_set_key = "trusted-monitoring" } } } }
      },
      {
        name     = "sd-byte"
        priority = 32
        action   = "block"
        statement = {
          rate_based = {
            limit = 100
            scope_down_statement = {
              byte_match = {
                positional_constraint = "EXACTLY"
                search_string         = "/login"
                field_to_match        = { uri_path = {} }
                text_transformation   = [{ priority = 0, type = "NONE" }]
              }
            }
          }
        }
      },
      {
        name      = "sd-not"
        priority  = 33
        action    = "block"
        statement = { rate_based = { limit = 100, scope_down_statement = { not = { ip_set_reference = { ip_set_key = "trusted-monitoring" } } } } }
      }
    ]
  }

  assert {
    condition = alltrue([
      for r in aws_wafv2_web_acl.this.rule :
      length(r.statement[0].rate_based_statement[0].scope_down_statement[0].and_statement) == 0 &&
      length(r.statement[0].rate_based_statement[0].scope_down_statement[0].or_statement) == 0
    ])
    error_message = "Single-condition scope-downs must not render and_statement or or_statement."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "sd-geo"]).statement[0].rate_based_statement[0].scope_down_statement[0].geo_match_statement[0].country_codes == tolist(["ES"])
    error_message = "Expected the geo_match scope-down to render as before."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "sd-ipset"]).statement[0].rate_based_statement[0].scope_down_statement[0].ip_set_reference_statement[0].arn == "arn:aws:wafv2:eu-west-1:123456789012:regional/ipset/trusted-monitoring/mock"
    error_message = "Expected the ip_set_reference scope-down to render as before."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "sd-byte"]).statement[0].rate_based_statement[0].scope_down_statement[0].byte_match_statement[0].search_string == "/login"
    error_message = "Expected the byte_match scope-down to render as before."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "sd-not"]).statement[0].rate_based_statement[0].scope_down_statement[0].not_statement[0].statement[0].ip_set_reference_statement[0].arn == "arn:aws:wafv2:eu-west-1:123456789012:regional/ipset/trusted-monitoring/mock"
    error_message = "Expected the not scope-down to render as before."
  }
}

run "reject_and_with_one_statement" {
  command = plan

  variables {
    custom_rules = [{
      name      = "bad"
      priority  = 40
      action    = "block"
      statement = { rate_based = { limit = 100, scope_down_statement = { and = { statements = [{ geo_match = { country_codes = ["ES"] } }] } } } }
    }]
  }

  expect_failures = [var.custom_rules]
}

run "reject_or_with_no_statements" {
  command = plan

  variables {
    custom_rules = [{
      name      = "bad"
      priority  = 40
      action    = "block"
      statement = { rate_based = { limit = 100, scope_down_statement = { or = { statements = [] } } } }
    }]
  }

  expect_failures = [var.custom_rules]
}

run "reject_and_without_statements" {
  command = plan

  variables {
    custom_rules = [{
      name      = "bad"
      priority  = 40
      action    = "block"
      statement = { rate_based = { limit = 100, scope_down_statement = { and = {} } } }
    }]
  }

  expect_failures = [var.custom_rules]
}

run "reject_item_without_supported_statement" {
  command = plan

  variables {
    custom_rules = [{
      name     = "bad"
      priority = 40
      action   = "block"
      statement = { rate_based = { limit = 100, scope_down_statement = { and = { statements = [
        { geo_match = { country_codes = ["ES"] } },
        { regex_match = { regex_string = "x" } }
      ] } } } }
    }]
  }

  expect_failures = [var.custom_rules]
}

run "reject_item_with_two_statements" {
  command = plan

  variables {
    custom_rules = [{
      name     = "bad"
      priority = 40
      action   = "block"
      statement = { rate_based = { limit = 100, scope_down_statement = { or = { statements = [
        { geo_match = { country_codes = ["ES"] }, ip_set_reference = { ip_set_key = "trusted-monitoring" } },
        { geo_match = { country_codes = ["PT"] } }
      ] } } } }
    }]
  }

  expect_failures = [var.custom_rules]
}

run "reject_not_with_two_leaves" {
  command = plan

  variables {
    custom_rules = [{
      name     = "bad"
      priority = 40
      action   = "block"
      statement = { rate_based = { limit = 100, scope_down_statement = { and = { statements = [
        { not = { geo_match = { country_codes = ["ES"] }, ip_set_reference = { ip_set_key = "trusted-monitoring" } } },
        { geo_match = { country_codes = ["PT"] } }
      ] } } } }
    }]
  }

  expect_failures = [var.custom_rules]
}

run "reject_scope_down_with_two_types" {
  command = plan

  variables {
    custom_rules = [{
      name     = "bad"
      priority = 40
      action   = "block"
      statement = { rate_based = { limit = 100, scope_down_statement = {
        geo_match = { country_codes = ["ES"] }
        and = { statements = [
          { geo_match = { country_codes = ["PT"] } },
          { ip_set_reference = { ip_set_key = "trusted-monitoring" } }
        ] }
      } } }
    }]
  }

  expect_failures = [var.custom_rules]
}

run "top_level_label_match" {
  command = plan

  variables {
    custom_rules = [{
      name      = "sd-label"
      priority  = 50
      action    = "block"
      statement = { rate_based = { limit = 100, scope_down_statement = { label_match = { scope = "LABEL", key = "awswaf:managed:aws:anonymous-ip-list:AnonymousIPList" } } } }
    }]
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "sd-label"]).statement[0].rate_based_statement[0].scope_down_statement[0].label_match_statement[0].scope == "LABEL"
    error_message = "Expected a top-level label_match_statement with scope LABEL."
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "sd-label"]).statement[0].rate_based_statement[0].scope_down_statement[0].label_match_statement[0].key == "awswaf:managed:aws:anonymous-ip-list:AnonymousIPList"
    error_message = "Expected the label_match key to be rendered."
  }
}

run "top_level_not_label_match" {
  command = plan

  variables {
    custom_rules = [{
      name      = "sd-not-label"
      priority  = 51
      action    = "block"
      statement = { rate_based = { limit = 100, scope_down_statement = { not = { label_match = { scope = "LABEL", key = "awswaf:managed:aws:bot-control:bot:verified" } } } } }
    }]
  }

  assert {
    condition     = one([for r in aws_wafv2_web_acl.this.rule : r if r.name == "sd-not-label"]).statement[0].rate_based_statement[0].scope_down_statement[0].not_statement[0].statement[0].label_match_statement[0].key == "awswaf:managed:aws:bot-control:bot:verified"
    error_message = "Expected not_statement > statement > label_match_statement."
  }
}

run "reject_top_level_not_empty" {
  command = plan

  variables {
    custom_rules = [{
      name      = "bad"
      priority  = 40
      action    = "block"
      statement = { rate_based = { limit = 100, scope_down_statement = { not = {} } } }
    }]
  }

  expect_failures = [var.custom_rules]
}

run "reject_top_level_not_with_two_leaves" {
  command = plan

  variables {
    custom_rules = [{
      name      = "bad"
      priority  = 40
      action    = "block"
      statement = { rate_based = { limit = 100, scope_down_statement = { not = { geo_match = { country_codes = ["ES"] }, label_match = { scope = "LABEL", key = "x" } } } } }
    }]
  }

  expect_failures = [var.custom_rules]
}

run "reject_top_level_label_match_with_another_type" {
  command = plan

  variables {
    custom_rules = [{
      name      = "bad"
      priority  = 40
      action    = "block"
      statement = { rate_based = { limit = 100, scope_down_statement = { label_match = { scope = "LABEL", key = "x" }, geo_match = { country_codes = ["ES"] } } } }
    }]
  }

  expect_failures = [var.custom_rules]
}
