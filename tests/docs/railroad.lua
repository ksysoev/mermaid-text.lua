-- The examples of https://mermaid.js.org/syntax/railroad.html (MIT) that this package does not draw yet, for
-- tests/test_docs.lua, as they are on the page. The ones it draws are in tests/diagram_samples.lua. The numbers are
-- those of the page of Mermaid 13, whose sections on ABNF and PEG have two examples each.

local ABNF = "line 1: `railroad-abnf` diagrams are not supported yet"
local PEG = "line 1: `railroad-peg` diagrams are not supported yet"

---@type mermaid_text.test.Unsupported[]
local unsupported = {
  {
    "10",
    {
      "railroad-abnf",
      'title "Email Address"',
      "",
      'address = local-part "@" domain ;',
      'local-part = 1*( ALPHA / DIGIT / "." / "-" ) ;',
      'domain = label *( "." label ) ;',
      'label = 1*( ALPHA / DIGIT / "-" ) ;',
    },
    ABNF,
  },
  {
    "11",
    {
      "railroad-abnf",
      'title "Phone Number"',
      "",
      'phone = [ "+" country-code ] subscriber ;',
      "country-code = 1*DIGIT ;",
      'subscriber = 1*( DIGIT / "-" / " " ) ;',
    },
    ABNF,
  },
  {
    "12",
    {
      "railroad-peg",
      'title "Calculator Grammar"',
      "",
      'Expression <- Term (("+" / "-") Term)* ;',
      'Term <- Factor (("*" / "/") Factor)* ;',
      'Factor <- Number / "(" Expression ")" ;',
      "Number <- Digit+ ;",
      'Digit <- "0" / "1" / "2" / "3" / "4" / "5" / "6" / "7" / "8" / "9" ;',
    },
    PEG,
  },
  {
    "13",
    {
      "railroad-peg",
      'title "Identifiers (keywords excluded)"',
      "",
      "Identifier <- !Keyword Letter Letter* ;",
      'Keyword <- "if" / "else" / "while" ;',
      'Letter <- "a" / "b" / "c" / "_" ;',
    },
    PEG,
  },
}

return unsupported
