data "external" "upstream" {
  program = ["sh", "${path.module}/.ci/outputs.sh"]
}

output "upstream" {
  value = {
    for o in jsondecode(data.external.upstream.result.body).data :
    o.attributes.name => o.attributes.value
  }
}
