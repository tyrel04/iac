# ICTPower — Azure Hub & Spoke Landing Zone

**Versione:** 1.0
**Data:** 2026-05-13
**Autore:** Manuel Barbetta
**Repository:** `c:\code\iac`

---

## 1. Sommario esecutivo

Questa guida descrive l'implementazione di una **landing zone Azure in topologia hub & spoke** secondo le linee guida del Microsoft Cloud Adoption Framework (CAF). L'architettura è realizzata con **Terraform** ed è organizzata su **3 subscription** distinte (Connectivity, Identity, Platform) per separare ruoli, RBAC e fatturazione.

Componenti principali consegnati:

- **Hub centrale** con Azure Firewall Standard, VPN Gateway site-to-site e Private DNS zones.
- **Spoke Identity** con Domain Controller `dc01` (nuova foresta AD greenfield).
- **Spoke Platform** con Web App pubblica (`hello barbetta.tech`).
- **Peering bidirezionale** tra hub e ciascuno spoke, con forced tunneling dell'egress attraverso il firewall.
- **Bypass intelligente** del firewall per il traffico Active Directory verso on-premises (performance e semplicità delle regole).

---

## 2. Architettura

### 2.1 Topologia logica

```
                          ┌─────────────────────────┐
                          │       On-Premises       │
                          │   LAN + VPN device      │
                          └────────────┬────────────┘
                                  IPsec│ S2S
                                       │
┌──────────────────────────────────────┼──────────────────────────┐
│  Subscription: Connectivity          │                          │
│                                      ▼                          │
│  ┌────────────────────────────────────────────────────────────┐ │
│  │  vnet-hub  10.0.0.0/16  (rg-hub-network)                   │ │
│  │  GatewaySubnet ── VPN GW                                   │ │
│  │  AzureFirewallSubnet ── Azure Firewall Std                 │ │
│  │  AzureBastionSubnet  (riservato per future Bastion)        │ │
│  └─────────▲─────────────────▲────────────────────────────────┘ │
│  Private DNS zones (rg-hub-dns)                                 │
└────────────│─────────────────│──────────────────────────────────┘
        peering           peering
             │                 │
   ┌─────────┴────────┐  ┌─────┴───────────┐
   │ Sub: Identity    │  │ Sub: Platform   │
   │ vnet-identity    │  │ vnet-app        │
   │ 10.1.0.0/16      │  │ 10.2.0.0/16     │
   │  snet-dc         │  │  snet-app-int   │
   │   └─ dc01 (.4)   │  │   └─ App Svc    │
   │  UDR 0/0 → AFW   │  │  UDR 0/0 → AFW  │
   │  UDR onprem → VGW│  │                 │
   └──────────────────┘  └─────────────────┘
```

### 2.2 Subscription model

| Subscription | Scopo | Resource groups | Owner suggerito |
|---|---|---|---|
| **Connectivity** | Servizi di rete condivisi (hub) | rg-hub-network, rg-hub-firewall, rg-hub-vpn, rg-hub-dns | NetOps / SecOps |
| **Identity** | Servizi di identità (AD DS) | rg-identity | Identity team |
| **Platform** | Workload applicativi | rg-app | App team |

> La separazione su subscription distinte non è obbligatoria in ambiente PoC ma è raccomandata per produzione: consente policy/RBAC/cost-management distinti.

### 2.3 Address plan

| Network | CIDR | Subnet | CIDR |
|---|---|---|---|
| Hub | `10.0.0.0/16` | AzureFirewallSubnet | `10.0.1.0/26` |
| Hub | | AzureFirewallManagementSubnet | `10.0.1.64/26` |
| Hub | | GatewaySubnet | `10.0.2.0/27` |
| Hub | | AzureBastionSubnet | `10.0.3.0/26` |
| Identity spoke | `10.1.0.0/16` | snet-dc | `10.1.1.0/24` |
| Platform spoke | `10.2.0.0/16` | snet-app-integration | `10.2.1.0/24` |
| On-prem (esempio) | `192.168.0.0/16` | — | — |

L'intero indirizzamento Azure è contenuto in `10.0.0.0/8` per facilitare regole firewall basate su una singola source CIDR.

---

## 3. Struttura del repository

```
iac/
├── connectivity/                  Subscription: Connectivity
│   ├── rg-hub-network/            VNet hub + 4 subnet
│   ├── rg-hub-firewall/           Azure Firewall + Policy + regole baseline
│   ├── rg-hub-vpn/                VPN GW + Local Network Gateway + Connection
│   └── rg-hub-dns/                Private DNS zones
├── identity/                      Subscription: Identity
│   └── rg-identity/               VNet spoke + dc01 + peering + UDR
├── platform/                      Subscription: Platform
│   └── rg-app/                    VNet spoke + App Service + peering + UDR
└── docs/
    └── ictpower-hub-spoke-guide.md  (questo documento)
```

Ogni cartella è un **root module Terraform** autonomo, con state separato. Si applicano in sequenza nell'ordine elencato in [§ 6 Ordine di deploy](#6-ordine-di-deploy).

---

## 4. Peering, routing e traffic flow

### 4.1 Tabella peering

Sono presenti **4 peering** (2 coppie speculari cross-subscription).

| Peering | Definito in | Subscription | Side flags |
|---|---|---|---|
| `peer-identity-to-hub` | `identity/rg-identity` | Identity | `allow_forwarded_traffic=true`, `use_remote_gateways=true` |
| `peer-hub-to-identity` | provider alias in `identity/rg-identity` | Connectivity | `allow_forwarded_traffic=true`, `allow_gateway_transit=true` |
| `peer-app-to-hub` | `platform/rg-app` | Platform | `allow_forwarded_traffic=true`, `use_remote_gateways=true` |
| `peer-hub-to-app` | provider alias in `platform/rg-app` | Connectivity | `allow_forwarded_traffic=true`, `allow_gateway_transit=true` |

> **Non c'è peering diretto Identity ↔ Platform**: il traffico spoke-to-spoke transita obbligatoriamente attraverso il firewall del hub.

### 4.2 Significato delle flag

| Flag | Lato | Effetto |
|---|---|---|
| `allow_forwarded_traffic` | entrambi | Permette pacchetti che non hanno origine direttamente nel VNet peerato (es. forwardati da AFW o da on-prem via VPN). Senza questa flag il firewall non può inoltrare traffico fra spoke. |
| `allow_gateway_transit` | hub | L'hub espone la propria VPN GW agli spoke. |
| `use_remote_gateways` | spoke | Lo spoke usa la VPN GW dell'hub invece di averne una propria (transitive routing). |

### 4.3 Route tables (UDR)

| Subnet | Route | Next hop | Razionale |
|---|---|---|---|
| `snet-dc` | `0.0.0.0/0` | AFW private IP | egress generale via firewall |
| `snet-dc` | `192.168.0.0/16` (on-prem) | `VirtualNetworkGateway` | bypass AFW per AD traffic (più performante e niente regole AD da gestire) |
| `snet-app-integration` | `0.0.0.0/0` | AFW private IP | egress App Service via firewall |

> Il route bypass per AD è la rotta più specifica e quindi prevale sul default. Soluzione standard per ridurre la complessità delle regole firewall per Kerberos/RPC dinamico.

### 4.4 Matrice di traffic flow

| Origine | Destinazione | Path effettivo | Regola AFW necessaria |
|---|---|---|---|
| dc01 → internet | egress generale | snet-dc → UDR 0/0 → AFW → SNAT | `AllowWindowsUpdate`, `AllowMicrosoftCore` |
| dc01 ↔ on-prem AD | Kerberos/LDAP/SMB | snet-dc → UDR onprem → VPN GW | nessuna (bypass) |
| App Service → internet | runtime/package fetch | snet-app-int → UDR 0/0 → AFW → SNAT | `AllowAppServiceRuntime`, `AllowMicrosoftCore` |
| dc01 ↔ App Service | spoke-to-spoke | UDR 0/0 → AFW → spoke peering | da aggiungere se serve |
| on-prem → dc01 | RDP, AD replica | VPN GW → peering hub→identity → snet-dc | NSG `allow-rdp-from-onprem` |
| Internet → App Service | HTTPS inbound | DNS pubblico → frontend Microsoft `*.azurewebsites.net` | non passa via AFW (inbound nativo Azure) |

### 4.5 DNS

- **Hub**: Azure DNS proxy abilitato sull'AFW (`dns.proxy_enabled = true`) per risolvere FQDN nelle network rules.
- **Spoke**: al momento utilizzano Azure DNS di default. **Dopo la promozione del DC** è necessario aggiornare il custom DNS dei VNet spoke a `10.1.1.4` per la risoluzione del dominio AD.
- **Private DNS zones** (rg-hub-dns) preconfigurate per private endpoint comuni (`blob`, `vaultcore`, `azurewebsites`, `database.windows.net`), linkate al VNet hub.

---

## 5. Regole baseline Azure Firewall

Configurate in `connectivity/rg-hub-firewall/main.tf`, Rule Collection Group `rcg-baseline`, priority 200.

### 5.1 Network rules (priority 100, Allow)

| Nome | Protocollo | Destinazione | Porta | Scopo |
|---|---|---|---|---|
| AllowAzureDNS | TCP+UDP | `168.63.129.16` | 53 | risoluzione DNS Azure (necessaria perché UDR 0/0 → AFW cattura anche DNS) |
| AllowNTP | UDP | `time.windows.com` (FQDN) | 123 | time sync — critico per Kerberos/AD |
| AllowKMS | TCP | service tag `AzureKMS` | 1688 | attivazione Windows Server |

### 5.2 Application rules (priority 200, Allow)

| Nome | FQDN / Tag | Scopo |
|---|---|---|
| AllowWindowsUpdate | FQDN tag `WindowsUpdate` | patching VM Windows |
| AllowMicrosoftCore | `*.microsoft.com`, `*.windows.net`, `*.windows.com`, `*.azure.com`, `*.azureedge.net` | telemetria, MS Defender, SDK Azure |
| AllowAppServiceRuntime | `*.azurewebsites.net`, `*.blob.core.windows.net`, `*.scm.azurewebsites.net`, `nodejs.org`, `registry.npmjs.org` | runtime e pacchetti App Service |

**Default**: tutto il traffico non match è **Deny implicito** (comportamento standard di Azure Firewall). Aggiungere rule collection group con priority più alta per workload specifici.

---

## 6. Ordine di deploy

L'ordine è obbligatorio per via delle dipendenze cross-module risolte tramite `data` source (es. lo spoke legge l'IP privato dell'AFW dal hub).

| # | Modulo | Crea | Dipendenze |
|---|---|---|---|
| 1 | `connectivity/rg-hub-network` | RG, VNet hub, 4 subnet | nessuna |
| 2 | `connectivity/rg-hub-firewall` | AFW + Policy + regole baseline | step 1 (AzureFirewallSubnet) |
| 3 | `connectivity/rg-hub-vpn` | VPN GW + LNG + Connection S2S | step 1 (GatewaySubnet) |
| 4 | `connectivity/rg-hub-dns` | Private DNS zones | step 1 (per il VNet link) |
| 5 | `identity/rg-identity` | VNet spoke, dc01, peering, UDR | step 1, 2, 3 |
| 6 | `platform/rg-app` | VNet spoke, App Service, peering, UDR | step 1, 2 |

> Step 5 e 6 sono indipendenti fra loro e si possono parallelizzare.

---

## 7. Prerequisiti

### 7.1 Account e permessi

- 3 subscription Azure attive (Connectivity / Identity / Platform) con `Owner` o `Contributor` + `User Access Administrator`.
- Possibilità di accettare peering cross-subscription (richiede ruolo `Network Contributor` sui resource group di destinazione di entrambi i lati).
- Permessi per creare service principal o login con utente interattivo via `az login`.

### 7.2 Tooling locale

- Terraform ≥ 1.5
- Azure CLI ≥ 2.60 (per `az login`)
- PowerShell 7+ (per esecuzione `promote-dc.ps1` sul DC dopo deploy)
- Client RDP / Azure Bastion per accedere al DC

### 7.3 Dati che dovrai fornire

Compilare i file `terraform.tfvars` di ogni modulo:

| Modulo | Variabile da impostare | Note |
|---|---|---|
| Tutti | `azure_subscription_id` | ID della subscription target del modulo |
| identity, platform | `connectivity_subscription_id` | ID della sub Connectivity (per provider alias) |
| `rg-hub-vpn` | `onprem_gateway_public_ip` | IP pubblico del VPN device on-prem |
| `rg-hub-vpn` | `onprem_address_space` | CIDR LAN on-prem (deve corrispondere in `rg-identity`) |
| `rg-hub-vpn` | `shared_key` | PSK IPsec — gestire via env var o Key Vault |
| `rg-identity` | `dc_admin_password` | password admin VM dc01 — env var consigliata |
| `rg-app` | `web_app_name` | nome globalmente unico su `*.azurewebsites.net` |

> **Best practice secret management**: usare variabili d'ambiente `TF_VAR_<nome>` invece di committare i valori sensibili. Esempio:
> ```powershell
> $env:TF_VAR_dc_admin_password = 'StrongPass!2026'
> $env:TF_VAR_shared_key        = 'YourPreSharedKey'
> ```

---

## 8. Procedura di deploy

### 8.1 Login e selezione subscription

```powershell
az login
az account list -o table
# Verifica gli ID e popola i tfvars di conseguenza
```

### 8.2 Apply di ogni modulo

Eseguire questi comandi **in sequenza**, una cartella alla volta:

```powershell
# Step 1
cd c:\code\iac\connectivity\rg-hub-network
terraform init
terraform plan -out tfplan
terraform apply tfplan

# Step 2
cd ..\rg-hub-firewall
terraform init
terraform plan -out tfplan
terraform apply tfplan

# Step 3 (lungo: VPN GW richiede 25-45 minuti)
cd ..\rg-hub-vpn
terraform init
terraform plan -out tfplan
terraform apply tfplan

# Step 4
cd ..\rg-hub-dns
terraform init
terraform plan -out tfplan
terraform apply tfplan

# Step 5
cd ..\..\identity\rg-identity
terraform init
terraform plan -out tfplan
terraform apply tfplan

# Step 6
cd ..\..\platform\rg-app
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

### 8.3 Verifica post-apply

Dopo lo step 5:

- Conferma che dc01 è running: `az vm show -g rg-identity -n dc01 --query "powerState"`
- Verifica peering: `az network vnet peering list -g rg-identity --vnet-name vnet-identity -o table`

Dopo lo step 6:

- Controlla l'URL della web app dall'output Terraform (`web_app_url`).
- Curl: dovresti ricevere `hello barbetta.tech`.

---

## 9. Post-deploy: promozione del Domain Controller

### 9.1 Connessione a dc01

Tre opzioni:

1. **VPN site-to-site da on-prem** (raccomandata) — la VPN deve essere già `Connected` (lo è dopo lo step 3). Da una macchina nella LAN on-prem: RDP a `10.1.1.4`.
2. **Azure Bastion** — non ancora deployata; aggiungibile nell'AzureBastionSubnet esistente.
3. **Jumpbox temporanea** — VM con public IP nel hub, da rimuovere dopo.

### 9.2 Esecuzione promozione

1. Login RDP con `azureadmin` + la password impostata in `TF_VAR_dc_admin_password`.
2. **Disk Management**: inizializza il data disk (32 GB) come `F:`, partizione NTFS.
3. Copia o incolla il contenuto di `identity/rg-identity/promote-dc.ps1` in PowerShell ISE.
4. Modifica i parametri all'inizio dello script:
   - `$DomainName = "corp.barbetta.tech"` (o altro nome dominio interno)
   - `$DomainNetbiosName = "CORP"`
   - `$DsrmPassword` (password DSRM diversa dall'admin password)
5. Esegui come Administrator. Il server si riavvia automaticamente al termine della promozione (~10 minuti).

### 9.3 Configurazione DNS post-promozione

Nel portale Azure:

1. Apri `vnet-identity` → DNS servers → Custom → aggiungi `10.1.1.4`. Salva.
2. Apri `vnet-app` → DNS servers → Custom → aggiungi `10.1.1.4`. Salva.
3. Le VM/App Service esistenti raccoglieranno il nuovo DNS al rinnovo DHCP (riavvio o `ipconfig /renew`).

> **Importante**: con DNS impostato sul DC, il DC stesso deve poter risolvere FQDN esterni. Il record forwarder è già configurato da `Install-ADDSForest` su Azure DNS (168.63.129.16) tramite UDR via AFW.

---

## 10. Troubleshooting

### 10.1 Peering "Disconnected" / `use_remote_gateways` fallisce

**Causa**: la VPN Gateway nel hub non era ancora pronta quando lo spoke ha tentato di peerare con `use_remote_gateways=true`.
**Fix**: completare lo step 3 prima dello step 5; in alternativa `terraform apply -replace=azurerm_virtual_network_peering.spoke_to_hub`.

### 10.2 App Service non esce su internet

**Sintomi**: timeout o `ENOTFOUND` durante deploy o runtime.
**Cause possibili**:
- `vnet_route_all_enabled = false` → l'app non forza tutto l'outbound nella VNet integration. **Fix**: verificare in `site_config`.
- UDR sul subnet integration manca o ha next hop sbagliato.
- Regola AFW deny: controllare i log AFW (`AzureDiagnostics`, categoria `AzureFirewallApplicationRule`).

### 10.3 dc01 non riesce a fare time sync

**Sintomi**: errore W32Time event ID 36, AD replication failing dopo promozione.
**Fix**: verificare regola `AllowNTP` in AFW e che `dns.proxy_enabled = true` sia attivo (necessario per FQDN-based network rules).

### 10.4 Spoke non riesce a raggiungere on-prem

**Sintomi**: `ping 192.168.x.x` fallisce dallo spoke; route effettive non includono CIDR on-prem.
**Cause**:
- `use_remote_gateways = false` sullo spoke side, oppure `allow_gateway_transit = false` sull'hub side.
- VPN Connection in stato non `Connected` — verificare in `rg-hub-vpn`.
- `local_network_gateway` con `address_space` errato o non comprende il CIDR specifico.

### 10.5 Costo inatteso

L'AFW Standard costa **~€800-900/mese** anche se idle. Per ambienti di sviluppo valutare:
- SKU `Basic` (~€350/mese, requisiti subnet aggiuntivi: `AzureFirewallManagementSubnet`).
- Sostituire con NVA open-source o stop/start AFW (deallocazione possibile tramite `azapi`).

---

## 11. Costi indicativi (Italy North, listino May 2026)

| Componente | SKU | Costo mensile stimato |
|---|---|---|
| Azure Firewall | Standard | ~€800 |
| VPN Gateway | VpnGw1 | ~€110 |
| Public IP Static (2) | Standard | ~€7 |
| VM dc01 | Standard_B2ms + StandardSSD | ~€55 |
| App Service Plan | B1 Linux | ~€12 |
| Storage Account / Log Analytics | minimal | ~€10 |
| Egress dati | dipende dal traffico | variabile |
| **Totale baseline (no traffico)** | | **~€1.000/mese** |

> Costi indicativi, escludono IVA. Variano in base a SKU scelti e regione.

---

## 12. Roadmap / next steps

Funzionalità non incluse in questa release ma raccomandate:

| Priorità | Tema | Descrizione |
|---|---|---|
| Alta | **State backend remoto** | Spostare i `tfstate` su Storage Account + container con state locking. |
| Alta | **Diagnostic settings AFW** | Inviare log a Log Analytics Workspace per audit e troubleshooting. |
| Media | **Azure Bastion** | Deploy in `AzureBastionSubnet` (già allocata) per accesso a dc01 senza VPN. |
| Media | **App Service custom domain** | Configurare binding `barbetta.tech` con certificato managed (richiede DNS verification fuori IaC). |
| Media | **GatewaySubnet UDR** | Forzare anche traffico inbound on-prem → spoke-app attraverso AFW (non già fatto perché complicherebbe AD bypass). |
| Bassa | **Spoke-to-spoke explicit rules** | Aggiungere regole AFW per dc01 ↔ app-service se servirà autenticazione AD dall'app. |
| Bassa | **Azure Policy** | Initiative per enforcement tag, network policies, deny public IP. |

---

## 13. Riferimenti

- [Microsoft CAF — Hub-spoke topology](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/azure-best-practices/hub-spoke-network-topology)
- [Azure Landing Zones reference architecture](https://learn.microsoft.com/azure/cloud-adoption-framework/ready/landing-zone/)
- [Azure Firewall — Network rules with FQDN destination](https://learn.microsoft.com/azure/firewall/fqdn-filtering-network-rules)
- [AzureRM provider — virtual_network_peering](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/virtual_network_peering)
- [Active Directory on Azure IaaS — design guide](https://learn.microsoft.com/azure/architecture/reference-architectures/identity/adds-extend-domain)

---

## Appendice A — Comandi di rollback

```powershell
# Distruzione di un singolo modulo (in ordine inverso)
cd c:\code\iac\platform\rg-app
terraform destroy

cd ..\..\identity\rg-identity
terraform destroy

cd ..\..\connectivity\rg-hub-dns
terraform destroy

cd ..\rg-hub-vpn
terraform destroy

cd ..\rg-hub-firewall
terraform destroy

cd ..\rg-hub-network
terraform destroy
```

> Lo state Terraform rimane locale: backup dei file `terraform.tfstate*` prima di distruggere.

---

## Appendice B — Glossario

| Termine | Definizione |
|---|---|
| **AFW** | Azure Firewall — servizio firewall managed L4/L7 |
| **CAF** | Cloud Adoption Framework — framework Microsoft di best practice |
| **DSRM** | Directory Services Restore Mode — password di recovery per AD DS |
| **LNG** | Local Network Gateway — rappresentazione Azure del device VPN on-prem |
| **NTDS** | New Technology Directory Services — database di AD |
| **PSK** | Pre-Shared Key — chiave condivisa per autenticazione IPsec |
| **SNAT** | Source Network Address Translation — traduzione IP sorgente |
| **UDR** | User Defined Route — rotta personalizzata in una route table |
| **VGW** | Virtual Network Gateway — VPN Gateway in Azure |
| **VNet** | Virtual Network — rete virtuale Azure |

---

*Documento generato per ICTPower — uso interno.*
