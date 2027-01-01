// Place at ams/dcl/cap/basePolicies.dcl. Role names must match the CDS model.
// Do not rename or move policies after release: admin policies depend on them.
POLICY {{VIEWER_ROLE}} {
    ASSIGN ROLE {{VIEWER_ROLE}} WHERE {{ATTRIBUTE_NAME}} IS NOT RESTRICTED;
}

POLICY {{MANAGER_ROLE}} {
    ASSIGN ROLE {{MANAGER_ROLE}} WHERE {{ATTRIBUTE_NAME}} IS NOT RESTRICTED;
}
