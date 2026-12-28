# Thin shim – source, dependencies and inputs live in _common/ecr.hcl.
include "root" {
  path = find_in_parent_folders("root.hcl")
}

include "common" {
  path = "${get_repo_root()}/_common/ecr.hcl"
}

inputs = {}
