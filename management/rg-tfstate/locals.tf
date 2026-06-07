# I tag vengono costruiti unendo quelli di default con eventuali tag
# aggiuntivi passati tramite la variabile global_tags. In questo modo
# tutte le risorse hanno sempre i tag obbligatori ma e' possibile
# aggiungerne altri senza modificare questo file.
locals {
  global_tags = merge(
    {
      Environment = var.environment
      ManagedBy   = "Terraform"
      Project     = "Azure-IaC"
      Scope       = "Management"
    },
    var.global_tags
  )
}
