# Migrating a BTP App from XSUAA to IAS and AMS

Verified 2027-01-01 with `@sap/xssec` 4.16.0, `@sap/ams` 3.10.0, and `@sap/cds` 10.2.3.

> **Maturity:** the `@sap/xssec` 4.16.0 README describes migration from XSUAA to authorization policies
> as being in a pilot phase, with guides to follow. The `@sap/ams` 3.10.0 changelog says the same about a
> usage guide for `HybridAuthProvider`. Check both for news, and rehearse in a non-productive subaccount.

## Concept Mapping

| XSUAA | AMS | Note |
|-------|-----|------|
| Scope `$XSAPPNAME.OrderViewer` | CDS role, or action on a resource | In CAP, `@requires` / `@restrict` stay unchanged |
| Role template | Base policy | One policy per CDS role is generated |
| Role attribute | Schema attribute with `IS NOT RESTRICTED` | Map it with `@ams.attributes` |
| Role with attribute values | Admin policy with `RESTRICT` | Recreated by the administrator |
| Role collection | Policy assignment, or a policy combining roles | Not converted automatically |
| `grant-as-authority-to-apps` | API permission group and internal policy | Technical callers need their own plan |

## Before You Start

- [ ] Trust exists between the BTP subaccount and the IAS tenant
- [ ] Business users exist in the Identity Directory of that tenant
- [ ] List all scopes, role templates, **role attributes**, and role collections in use
- [ ] List all callers: approuter, Work Zone, other apps, jobs, event consumers
- [ ] List every called service that accepts only XSUAA tokens
- [ ] Each role has a test for allowed and denied access

## Stage 1: Accept Both Tokens

Add the identity service and keep the XSUAA binding.

```yaml
# Identity service configuration
xsuaa-cross-consumption: true   # needed for the token exchange
```

**CAP Node.js** accepts XSUAA tokens as a fallback when credentials exist for both:

```json
{
  "cds": {
    "requires": {
      "[production]": {
        "auth": "ias",
        "xsuaa": true
      }
    }
  }
}
```

XSUAA users keep their roles from scopes. IAS users have **no** roles yet, so do not send them to the
app before stage 2.

## Stage 2: Keep Scopes Working for IAS Users

The libraries can exchange an IAS **user** token for an XSUAA token. Pick one mode:

| Goal | Node.js (`primaryContextType`) | Java (`TokenExchangeMode`) |
|------|-------------------------------|----------------------------|
| Keep checking XSUAA scopes as before | `XsuaaSecurityContext` | `FORCE_XSUAA` |
| Use AMS, with XSUAA scopes as an addition | `IdentityServiceSecurityContext` (default) | `PROVIDE_XSUAA` |

**Plain Node.js, keep scopes:**

```javascript
const { IdentityService, XsuaaService, XsuaaLegacyExtension, createSecurityContext } = require('@sap/xssec')

const xsuaaService = new XsuaaService(xsuaaCredentials)
const identityService = new IdentityService(identityCredentials, {
  xsuaaLegacyExtension: { primaryContextType: XsuaaLegacyExtension.XSUAA_SECURITY_CONTEXT }
})

// inside the request handler: pass both services and a new options object each time
const securityContext = await createSecurityContext([identityService, xsuaaService], { req })
```

**CAP Node.js:** `cds.requires.auth.config` is passed on to `IdentityService`:

```json
{
  "auth": {
    "kind": "ias",
    "config": { "xsuaaLegacyExtension": { "primaryContextType": "XsuaaSecurityContext" } }
  },
  "xsuaa": true
}
```

This CAP setting was read from the `@sap/cds` 10.2.3 source, not from a CAP guide. Retest after upgrades.

**Spring Boot:**

```yaml
sap:
  spring:
    security:
      hybrid:
        token:
          exchange:
            mode: forcexsuaa   # disabled | providexsuaa | forcexsuaa
```

**Technical tokens are never exchanged.** In XSUAA-primary mode they still arrive as an IAS context,
without scope methods. Reject them or authorize them separately.

## Stage 3: Add AMS and Map Scopes to Policies

1. Run `cds add ams`, review the generated policies, and add `WHERE` conditions for attributes.
2. Deploy the base policies.
3. Switch to the default (IAS-primary) mode: `"xsuaaLegacyExtension": true`.
4. Combine assigned policies with policies derived from the old scopes:

```javascript
// server.js, CAP Node.js (ES module)
import cds from '@sap/cds'
import { amsCapPluginRuntime, HybridAuthProvider } from '@sap/ams'

const scopeToPolicy = {
  OrderViewer: 'cap.OrderViewer',
  OrderManager: 'cap.OrderManager'
}

cds.on('served', async () => {
  const { ams, authProvider } = amsCapPluginRuntime
  await ams.whenReady(30)
  if (!cds.env.requires.xsuaa?.credentials) return // mocked users locally, or migration finished

  authProvider.xssecAuthProvider = new HybridAuthProvider(ams, scopeToPolicy)
    .withXsAppName(cds.env.requires.xsuaa.credentials.xsappname)
    .withCombinedAuthorizationsEnabled(true)
})
```

Users now have the **sum** of their assigned policies and their old scopes. Nobody loses access while
administrators assign policies. Removing a policy does not remove access that an old scope still gives.

### Warning: Role Attributes Are Not Mapped

`HybridAuthProvider` maps scope **names** only. Suppose a user's XSUAA role was limited to `Region = EMEA`.
If the scope maps to a policy with `Region IS NOT RESTRICTED`, AMS adds no limit and the user may see all
regions. Before you enable the mapping, do one of these for every role that has attributes:

- leave the scope unmapped, and assign a restricted admin policy first
- pass a mapper **function** instead of an object, read the attribute, and return a matching restricted policy
- keep the old attribute filter in the app, and prove with a test that it still applies to IAS users

## Stage 4: Assign Policies and Remove XSUAA

1. For each role collection, create the admin policy and assign its users.
2. Log requests that still depend on an old scope, or compare access per user.
3. In a test landscape, turn off `withCombinedAuthorizationsEnabled` and run all role tests.
4. Turn it off in production. Keep the XSUAA binding for an agreed period.
5. Remove the token exchange, the hybrid provider, `"xsuaa": true`, and then the XSUAA binding.

Delete the XSUAA instance last. Its role collections and assignments cannot be recovered from the app.

## Exit Checks and Rollback

| Stage | Continue when | Roll back by |
|-------|---------------|--------------|
| 1 | XSUAA users see no change | Setting `auth` back to `xsuaa` |
| 2 | IAS users pass the same role tests | Sending users back to XSUAA sign-in |
| 3 | Role **and attribute** tests pass for both tokens | Returning to XSUAA-primary mode |
| 4 | No request depends on old scopes | Turning combined authorizations on again |

Rollback works only while the XSUAA instance and its role collections exist.

## Multitenant Apps

- Move tenants one at a time. In Node.js, subclass `XsuaaLegacyExtension` and override `appliesTo` with a tenant list
- XSUAA `tenant-mode: shared` corresponds to `multi-tenant: true` on the identity service
- Each customer's administrator assigns policies in their own tenant, so plan time for it
- Check that both tokens resolve to the same tenant ID before any tenant goes live

## Sources

- [@sap/xssec README: migration and XSUAA legacy extension](https://www.npmjs.com/package/@sap/xssec)
- [@sap/ams README: HybridAuthProvider](https://www.npmjs.com/package/@sap/ams)
- [Java libraries: token exchange for hybrid authentication](https://github.com/SAP/cloud-security-services-integration-library#24-token-exchange-for-hybrid-authentication)
- [CAP: Authentication](https://cap.cloud.sap/docs/guides/security/authentication)
- [BTP Developer Guide: XSUAA to AMS](https://github.com/SAP-samples/btp-developer-guide-cap/tree/main/documentation/xsuaa-to-ams)
