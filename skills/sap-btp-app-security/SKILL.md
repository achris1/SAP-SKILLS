---
name: sap-btp-app-security
description: >
  SAP BTP application security skill for sign-in with SAP Cloud Identity Services (IAS),
  authorization with the Authorization Management Service (AMS), and migration from XSUAA.
  Use when choosing between IAS and XSUAA, running "cds add ias" or "cds add ams", writing
  DCL policies, using @ams.attributes, deploying policies, accepting IAS and XSUAA tokens
  together, or debugging 401/403 in an IAS-based app. If the user mentions AMS, DCL,
  authorization policies, HybridAuthProvider, xsuaa-cross-consumption, or replacing XSUAA,
  use this skill.
license: MIT
metadata:
  author: SAP Skills Community
  version: "1.0.0"
  last_verified: "2027-01-01"
---

# SAP BTP Application Security — IAS, AMS, and XSUAA Migration

## Related Skills
- `sap-security-authorization` — XSUAA `xs-security.json` reference, IAS/IPS administration, PFCG, SoD, compliance
- `sap-cap-advanced` — CAP multitenancy, deployment, remote services
- `sap-kyma-runtime` — Kyma deployment, API Rules, service bindings
- `sap-odata` — OData status codes and service design

## Quick Start

**Choose the setup first:**

| Situation | Use | Why |
|-----------|-----|-----|
| New CAP app | IAS + AMS | CAP prefers IAS and advises against starting new projects on XSUAA |
| New app that calls XSUAA-only services | IAS + AMS, with `xsuaa-cross-consumption: true` | IAS users can still reach services that need XSUAA tokens |
| Existing XSUAA app, nothing forcing a change | Stay on XSUAA, plan the move | XSUAA still supports existing apps; migration guidance is still maturing |
| Existing app, some callers or tenants move to IAS | Hybrid (both tokens) | Existing scopes keep working during the move |
| App cannot get its users into the Identity Directory | XSUAA for now | AMS policies are assigned to users in that directory |

**New CAP Node.js app:**

```bash
cds add ams                # also adds IAS
npm install
cds build --production     # generates base policies and the policy deployer
cds watch                  # mocked users, policies evaluated locally
```

After deployment, assign policies in the SAP Cloud Identity Services admin console:
**Applications & Resources → your application → Authorization Policies**.

**Existing XSUAA app:** read `references/xsuaa-to-ams-migration.md` before changing any binding.

## Core Concepts

### Who Does What

| Concern | XSUAA | IAS + AMS |
|---------|-------|-----------|
| Issues the app's token | XSUAA | IAS |
| Defines permissions | Scopes and role templates in `xs-security.json` | DCL policies |
| Groups permissions for users | Role collections in BTP cockpit | Base and admin policies in the Cloud Identity Services admin console |
| Row-level restriction | Role attributes | `WHERE` / `RESTRICT` conditions on schema attributes |
| Carried in the token | Scopes and attributes | Identity only; policies are **not** in the token |
| Permission change takes effect | With a new token | After the app polls a new policy bundle; no new token needed |

### Request Flow with AMS

```
User → IAS (sign-in) → token → App
                                 ├── @sap/xssec validates the token
                                 └── AMS library checks policies locally
                                        ▲
                                        └── polls the policy bundle from AMS
```

AMS evaluates policies inside the app, so an authorization check makes no remote call.

### AMS Vocabulary

| Term | Meaning |
|------|---------|
| **DCL** | Data Control Language, used to write policies |
| **schema.dcl** | Declares attributes that policies can filter on |
| **Base policy** | Shipped by the developer with the app |
| **Admin policy** | Created at runtime by an administrator, usually by restricting a base policy |
| **Internal policy** | Hidden from administrators; used for technical callers |
| **DCN** | Compiled DCL, used for local evaluation |
| **Policy deployer** | Small Node.js app that uploads base policies |

In CAP, a policy assigns a **CDS role**. Keep `@requires` and `@restrict` in the model as
the definition of what each role may do. Do not repeat those rules in DCL.

## Common Patterns

### Pattern 1: CAP Model with Roles and a Filter Attribute

```cds
using { shop } from '../db/schema';

service OrderService @(requires: 'authenticated-user') {
  @restrict: [
    { grant: 'READ', to: 'OrderViewer' },
    { grant: '*',    to: 'OrderManager' }
  ]
  entity Orders as projection on shop.Orders;
}

annotate OrderService.Orders with @ams.attributes: { Region: (region) };
```

`cds build` generates `ams/dcl/schema.dcl` and `ams/dcl/cap/basePolicies.dcl`. The generated
policies assign roles **without** a filter. Edit them so administrators can restrict `Region`:

```sql
POLICY OrderViewer {
    ASSIGN ROLE OrderViewer WHERE Region IS NOT RESTRICTED;
}
```

`IS NOT RESTRICTED` grants full access by default, and lets administrators narrow it later.
The build does not overwrite DCL files that you changed by hand.

### Pattern 2: Test Policies Locally

Put test-only policies in the `local` package. They are ignored when policies are uploaded.

```sql
// ams/dcl/local/testPolicies.dcl
POLICY OrderViewerEMEA {
    USE cap.OrderViewer RESTRICT Region = 'EMEA';
}
```

```json
{
  "cds": {
    "requires": {
      "[development]": {
        "auth": {
          "kind": "mocked",
          "users": {
            "alice": { "policies": ["cap.OrderViewer"] },
            "bob":   { "policies": ["local.OrderViewerEMEA"] },
            "carol": { "policies": [] }
          }
        }
      }
    }
  }
}
```

Expected: `alice` reads every region, `bob` reads EMEA only, `carol` gets 403.
Always use the package name (`cap.OrderViewer`); `OrderViewer` alone grants nothing.

### Pattern 3: Wait for Policies at Startup (CAP Node.js)

The CAP Node.js plugin does not wait for the first policy bundle by itself.

```javascript
// server.js (ES module; use require() in a CommonJS project)
import cds from '@sap/cds'
import { amsCapPluginRuntime } from '@sap/ams'

cds.on('served', async () => {
  await amsCapPluginRuntime.ams.whenReady(30) // seconds; rejects on timeout
})
```

Spring Boot starters run this check by default with a 30 second timeout.

### Pattern 4: Deploy Policies

**Cloud Foundry:** `cds add mta`, then `cds up`. The app needs two parts:
- an `identity` instance, plan `application`, with `authorization.enabled: true`
- a policy deployer task, bound with `credential-type: X509_GENERATED`, that runs before the app

See `templates/mta-ias-ams.yaml`.

**Kyma:** `cds add kyma`, then `cds up --to k8s --namespace {{NAMESPACE}}`. Build the deployer as
its own image and bind it to the same identity instance. SAP's example runs it as a Kubernetes `Job`.

**CAP Java:** add `com.sap.cloud.security.ams:spring-boot-starter-cap-ams`. Policies live in
`srv/src/main/resources/ams`. The deployer is still the Node.js one, at `srv/src/gen/policies`.

### Pattern 5: Plain Node.js (Express)

```javascript
// authenticate and amsMw are set up as shown in the @sap/ams README
app.use(authenticate)
app.use(amsMw.authorize())
app.get('/orders', amsMw.checkPrivilege('read', 'orders'), listOrders)
```

Use `precheckPrivilege` when the handler must still check conditions on the single record.
Outside CAP, policies use `GRANT action ON resource` instead of `ASSIGN ROLE`.

### Pattern 6: App-to-App Calls and Technical Users

Administrators assign policies to **users**. A technical caller gets access through the API
permission groups that its IAS application may consume (`ias_apis` in the token).

1. Publish the group under `provided-apis` of the identity instance.
2. The administrator adds it as a dependency of the calling application.
3. Map the group to an internal policy:

```sql
// ams/dcl/internal/apiPolicies.dcl
INTERNAL POLICY ReadOrders {
    USE cap.OrderViewer RESTRICT Region IN ('EMEA', 'APJ');
}
```

```javascript
// server.js, before requests are served
import { amsCapPluginRuntime, TECHNICAL_USER_FLOW, PRINCIPAL_PROPAGATION_FLOW } from '@sap/ams'

const toInternalPolicy = api => `internal.${api}`
amsCapPluginRuntime.authProvider.xssecAuthProvider
  .withApiMapper(toInternalPolicy, TECHNICAL_USER_FLOW)
  .withApiMapper(toInternalPolicy, PRINCIPAL_PROPAGATION_FLOW)
```

With principal propagation, the mapped policy is an **upper limit** on the user's own policies.

CAP also grants a technical user any CDS role that has the **same name** as a consumed API group.
Do not name a group after a role unless you want that.

### Pattern 7: Accept IAS and XSUAA Tokens Together

| Stack | Setting |
|-------|---------|
| CAP Node.js | `auth: "ias"` plus `"xsuaa": true` under `cds.requires`, both services bound |
| Plain Node.js | `createSecurityContext([identityService, xsuaaService], { req })` |
| Spring Boot | Bind both; set `sap.spring.security.hybrid.token.exchange.mode` |

Accepting both tokens does not give IAS users their old XSUAA scopes. That needs a token
exchange or policies. See `references/xsuaa-to-ams-migration.md`.

## Error Catalog

| Error | Cause | Fix |
|-------|-------|-----|
| 403 although a policy was just assigned | Policy bundle not refreshed yet | Wait up to a few minutes and retry; a new token does not help |
| 403 for a mocked user with a policy | Policy name lacks its package | Use `cap.OrderViewer`, not `OrderViewer` |
| 403 for an app-to-app call | API name misspelled in the mapper, so a limiting policy is missing | Match the group name exactly; the special group is `principal-propagation` |
| 403 after a base policy was renamed or moved | Admin policies that reference it drop out of the bundle | Restore the old policy; add a new one beside it |
| 2xx where 403 was expected | Another assigned policy, or a role from `ias_apis`, grants access | Remove leftover assignments; check API group names against CDS roles |
| `No authorization data loaded` | Check ran before the first bundle arrived | Wait with `whenReady()`; see Pattern 3 |
| `Could not find SAP Identity Service credentials` | No identity binding under `cds.requires.auth` | Bind the identity instance, or use `mocked` locally |
| `no IAS instance bound to application` at startup | `auth` is `ias` without a binding | Bind the instance or switch the auth kind |
| `Token exchange failed` (Java) | XSUAA or IAS binding missing | Bind both services |
| Token exchange returns 401 | `xsuaa-cross-consumption` missing | Set it to `true` on the identity service |
| `checkLocalScope` is not a function | XSUAA-primary mode received an IAS technical token, which is never exchanged | Reject that token or authorize it separately |
| Attribute filter has no effect | Base policy has no `WHERE` condition on the attribute | Add `WHERE <Attribute> IS NOT RESTRICTED` |
| `SYNTAX_ERROR` ... `token recognition error at: '--'` | SQL-style comment in a DCL file | Use `//` for comments |
| Token request rejected by IAS | Request made without the client certificate | Call `/oauth2/token` over mTLS with the bound certificate |

Set the log level of the AMS library to debug to list the policies used in each check.

## Performance Tips

- Checks run in memory. Do not add your own cache for AMS decisions, or removed access will linger
- Keep filter attributes few and shared across the domain; CAP suggests fewer than 10
- Index the database columns mapped in `@ams.attributes`, because filters become `WHERE` conditions
- Reuse one `IdentityService` and one `XsuaaService` instance per app, so their caches work
- The XSUAA legacy extension caches 100 exchanged contexts by default; raise it for many active users
- Remove the token exchange after migration, because each uncached user costs extra token requests

## Bundled Resources

| File | When to Read |
|------|--------------|
| `references/xsuaa-to-ams-migration.md` | Moving an existing app from XSUAA, stage by stage |
| `references/ams-dcl-guide.md` | Writing, restricting, testing, and changing policies |
| `templates/mta-ias-ams.yaml` | Cloud Foundry deployment of a CAP Node.js app with IAS and AMS |
| `templates/schema.dcl` | Attribute declarations |
| `templates/base-policies.dcl` | Starter base policies |

## Gotchas

- **Policies are not in the token**: decoding the JWT shows who the user is, not what they may do
- **Scope mapping can widen access**: a scope mapped to an unrestricted policy ignores old XSUAA role attributes; see the migration guide
- **Generated policies are unfiltered**: `@ams.attributes` alone does not let administrators restrict anything
- **Do not mix role sources in one `@restrict` entry**: the AMS filter then also applies to the role from custom logic
- **`autoDeployDcl` overwrites policies**: never enable it while bound to a productive identity instance
- **Technical users**: the CAP guide says AMS policies cannot address them; that concerns assignment. Access through internal policies (Pattern 6) is documented in the AMS guide
- **No JDK needed for local tests**: `@sap/ams-dev` version 3 bundles the DCL compiler; older tutorials still ask for Java
- **Shared instances**: do not share an identity or XSUAA instance with untrusted clients; they could call endpoints as `internal-user`

## Source Documentation

- [CAP: Authentication](https://cap.cloud.sap/docs/guides/security/authentication)
- [CAP: Users and Roles](https://cap.cloud.sap/docs/guides/security/cap-users)
- [SAP Cloud Identity Services Developer Guide: Getting Started](https://sap.github.io/cloud-identity-developer-guide/Authorization/GettingStarted.html)
- [Developer Guide: Instance-Based Authorization in CAP](https://sap.github.io/cloud-identity-developer-guide/CAP/InstanceBasedAuthorization.html)
- [Developer Guide: Technical Communication](https://sap.github.io/cloud-identity-developer-guide/Authorization/TechnicalCommunication.html)
- [Developer Guide: Deploying DCL](https://sap.github.io/cloud-identity-developer-guide/Authorization/DeployDCL.html)
- [Developer Guide: Troubleshooting](https://sap.github.io/cloud-identity-developer-guide/Troubleshooting.html)
- [BTP Developer Guide: XSUAA to AMS tutorial](https://github.com/SAP-samples/btp-developer-guide-cap/tree/main/documentation/xsuaa-to-ams)
- [@sap/ams](https://www.npmjs.com/package/@sap/ams) and [@sap/xssec](https://www.npmjs.com/package/@sap/xssec)
- [Java security libraries](https://github.com/SAP/cloud-security-services-integration-library)
