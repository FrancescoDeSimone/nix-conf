# healthrecord-bridge: pure-Python HL7 C-CDA -> FHIR R4 converter used by
# MediKeep's C-CDA / MyChart zip importer (requirements-import.txt).
{
  lib,
  buildPythonPackage,
  fetchurl,
  lxml,
}:
buildPythonPackage rec {
  pname = "healthrecord-bridge";
  version = "0.2.1";
  format = "wheel";

  src = fetchurl {
    url = "https://files.pythonhosted.org/packages/b6/4e/db3874f6464fe33f1b7d1abbddb56924b94045735d096bc73573c9b92faf/healthrecord_bridge-${version}-py3-none-any.whl";
    hash = "sha256-+qlOfJG9lZERORxeIShzo8CzejOQlbrRtdririxG7Fk=";
  };

  dependencies = [
    lxml
  ];

  pythonImportsCheck = [
    "healthrecord_bridge"
    "healthrecord_bridge.ccda"
  ];

  meta = {
    description = "Convert personal health record exports (HL7 C-CDA) into FHIR R4";
    homepage = "https://github.com/barkerd427/healthrecord-bridge";
    license = lib.licenses.mit;
    mainProgram = "hrb";
  };
}
