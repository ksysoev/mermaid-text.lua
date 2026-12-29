-- Railroad diagrams: what the parsers (lua/mermaid_text/railroad.lua, lua/mermaid_text/railroad_ebnf.lua,
-- lua/mermaid_text/railroad_abnf.lua, lua/mermaid_text/railroad_peg.lua) read, and what the drawing (lua/mermaid_text/railroad_layout.lua) says. More drawings are in tests/diagram_samples.lua.

local MiniTest = require("mini.test")

local mermaid = require("mermaid_text")
local neovim = require("tests.neovim_measure")
local railroad = require("mermaid_text.railroad")
local railroad_abnf = require("mermaid_text.railroad_abnf")
local railroad_ebnf = require("mermaid_text.railroad_ebnf")
local railroad_peg = require("mermaid_text.railroad_peg")
local read = require("mermaid_text.source").read

local eq = MiniTest.expect.equality

local T = MiniTest.new_set()

local PREFIXES = {
  sequence = "",
  choice = "/",
  optional = "?",
  zero_or_more = "*",
  one_or_more = "+",
  exception = "-",
  followed_by = "&",
  not_followed_by = "!",
}

-- An expression in short: `"text"`, `name`, `?text?`, `<characters>`, and `(a b)` for what is made of others, with its sign
-- and its count first.
local function short(node)
  if node.kind == "terminal" then
    return '"' .. node.text .. '"'
  elseif node.kind == "special" then
    return "?" .. node.text .. "?"
  elseif node.kind == "characters" then
    return "<" .. node.text .. ">"
  elseif node.kind == "nonterminal" then
    return node.text
  end
  local items = {}
  for index, item in ipairs(node.items) do
    items[index] = short(item)
  end
  return PREFIXES[node.kind] .. (node.count or "") .. "(" .. table.concat(items, " ") .. ")"
end

local PARSERS = {
  ["railroad"] = railroad,
  ["railroad-ebnf"] = railroad_ebnf,
  ["railroad-abnf"] = railroad_abnf,
  ["railroad-peg"] = railroad_peg,
}

-- The rules of `source` in short, and the title.
local function outline(source)
  local parser = PARSERS[source:match("^[%a-]+")]
  local model, err = parser.parse(assert(read(source, neovim)).lines, neovim)
  assert(model, err and err.message)
  local found = {}
  for index, rule in ipairs(model.rules) do
    found[index] = rule.name .. " = " .. short(rule.expression)
  end
  return found, model.title
end

local function draw(source, limits)
  local diagram, err = mermaid.render(source, { measure = neovim, limits = limits })
  return diagram and diagram.lines, err
end

T["reads EBNF:"] = MiniTest.new_set()

-- { name, what follows the keyword, rules, title }
local EBNF = {
  { "a sequence, with and without commas", '\na = b "c" , d;', { 'a = (b "c" d)' } },
  { "alternatives of sequences", '\na = b c | "d" | e f ;', { 'a = /((b c) "d" (e f))' } },
  { "signs after an element", "\na = b? c* d+ ;", { "a = (?(b) *(c) +(d))" } },
  { "signs after white space and after each other", "\na = b ? c * + ;", { "a = (?(b) +(*(c)))" } },
  { "signs after brackets", "\na = (b | c)+ [d]* ;", { "a = (+(/(b c)) *(?(d)))" } },
  { "brackets", "\na = [ b ] { c d } ( e ) ;", { "a = (?(b) *((c d)) e)" } },
  { "an exception, and signs after it", '\na = b - "c" - d* e ;', { 'a = (*(-(-(b "c") d)) e)' } },
  { "names with dashes", "\na-b = c-d - e ;", { "a-b = -(c-d e)" } },
  { "special sequences", "\na = ? any  thing ? | b ? c #35; ?? ;", { "a = /(?any  thing? (b ?(?c #?)))" } },
  { "special sequences between commas", "\na = b,?c?,d? ;", { "a = (b ?c? ?(d))" } },
  {
    "signs after white space around more syntax",
    '\na = (b | c) ? d ("," e) ? ;\nf = b ? | c ? ;\ng = (b ? c) ? ;',
    { 'a = (?(/(b c)) d ?(("," e)))', "f = /(?(b) ?(c))", "g = ?((?(b) c))" },
  },
  {
    "signs after white space around quotes, comments and commas",
    "\na = b ? \"?\" c ? '?' d ? , e ? ;\nf = b ? %% c?\n d ? /* e? */ g ? (* h? *) ;",
    { 'a = (?(b) "?" ?(c) "?" ?(d) ?(e))', "f = (?(b) ?(d) ?(g))" },
  },
  { "a special sequence after an element", "\na = b ? c's d-e ? ;", { "a = (b ?c's d-e?)" } },
  {
    "signs after white space with a sequence between them",
    "\na = b ? c , d ? | b ? (c d) ? | b ? c* d ? | b ? c - d ? ;",
    { "a = /((?(b) c ?(d)) (?(b) ?((c d))) (?(b) *(c) ?(d)) (?(b) ?(-(c d))))" },
  },
  {
    "a name that ends in the sign of an exception",
    '\na = b- "c" | d- e | f-? g ? ;',
    { 'a = /(-(b "c") -(d e) -(f ?g?))' },
  },
  { "an exception right after a name", "\na = b-\"c\" d-(e) f--'g' ;", { 'a = (-(b "c") -(d e) f-- "g")' } },
  { "both signs of a definition", "\na ::= b;c=d;", { "a = b", "c = d" } },
  { "a rule on the line of the keyword", " a = b ;", { "a = b" } },
  { "a rule over several lines", "\na\n=\nb\n|\nc\n;", { "a = /(b c)" } },
  {
    "quotes and escapes",
    [[

a = "b 'c' \"d\"" 'e "f" \'g\'' "\\\n\x" ;]],
    { [[a = ("b 'c' "d"" "e "f" 'g'" "\]] .. '\nx")' },
  },
  {
    "signs of the syntax in quotes",
    '\na = "%% b; (* c *) /* d */ %%{e}%%" ;',
    {
      'a = "%% b; (* c *) /* d */ %%{e}%%"',
    },
  },
  { "entity codes", '\na = "#quot;#59;" ;', { 'a = "";"' } },
  {
    "comments",
    "\n%% x\na = (* b ; *) c /* d\n; */ e %% f ;\n%%{init: {}}%% ;\n%%{ not closed\ng = h ; %%{ i",
    { "a = (c e)", "g = h" },
  },
  { "no-break and wide spaces, and CRLF", "\r\n\194\160a\227\128\128=\194\160b\194\160;\r", { "a = b" } },
  { "a title", '\ntitle "A \\"b\\""\ntitle "C  #amp; d" %% e\na = b ;', { "a = b" }, "C & d" },
  { "a title without quotes", "\ntitle A 'b'\na = b ;", { "a = b" }, "A 'b'" },
  { "a title with `%%` in quotes", '\ntitle "50%% off" %% b\na = b ;', { "a = b" }, "50%% off" },
  { "a title with a comment", '\ntitle "A" b %% c\na = b ;', { "a = b" }, '"A" b' },
  { "an empty title", "\ntitle\ntitle\na = b ;", { "a = b" } },
  {
    "names that start like statements",
    "\ntitles = title style ;\nclass = accTitle ;\ntitle = b ;",
    {
      "titles = (title style)",
      "class = accTitle",
      "title = b",
    },
  },
  { "texts for screen readers", "\naccTitle: b ; c\naccDescr: d\naccDescr {\ne = f ;\n}\na = b ;", { "a = b" } },
  { "texts for screen readers below a rule", "\na = b ;\nacctitle: c\nACCDESCR { d }", { "a = b" } },
  { "a directive that nothing closes", "\n%%{ b\na = b ;\n%%{init: {}}%%\nc = d ;", { "a = b", "c = d" } },
  { "two directives with nothing between them", "\n%%{a}%%%%{b}%% a = b ;\nc = d ;", { "a = b", "c = d" } },
  { "a directive that another one starts in", "\n%%{a %%{b}%% a = b ;\nc = d ;", { "c = d" } },
  { "a repetition right after a directive", "\na = %%{a}%%{b}%% ;\n;", { "a = *(b)" } },
  {
    "names that are words of styling",
    '\na = b\nclass c\nstyle d\nclick e "(" ;',
    { 'a = (b class c style d click e "(")' },
  },
  { "two rules of one name", "\na = b ;\na = c ;", { "a = b", "a = c" } },
  {
    "styling",
    '\nclassDef x fill:#f00,stroke:red;\na:::x = b:::x,y? "c":::x ::icon(fa:d) ;\nclass a x\nstyle a fill:red\n'
      .. 'linkStyle 0 stroke:red\nclick a "https://a.b/c?d=e" "f" _blank\nclick a call b()\nlink a: b @ c\n'
      .. "links a: {}\nd::icon(e) = f ; style d fill:red;",
    { 'a = (b ?(y) "c")', "d = f" },
  },
}

for _, case in ipairs(EBNF) do
  T["reads EBNF:"][case[1]] = function()
    eq({ outline("railroad-ebnf" .. case[2]) }, { case[3], case[4] })
  end
end

T["reads ABNF:"] = MiniTest.new_set()

-- { name, what follows the keyword, rules, title }
local ABNF = {
  { "a sequence and alternatives", '\na = b "c" / d / e f ;', { 'a = /((b "c") d (e f))' } },
  { "brackets", "\na = [ b / c ] ( d / e ) f ;", { "a = (?(/(b c)) /(d e) f)" } },
  { "repetitions", '\na = *b 1*c 0*d 1*( e f ) *"g" ;', { 'a = (*(b) +(c) *(d) +((e f)) *("g"))' } },
  {
    "counted repetitions",
    "\na = 2*5b 3c 2*d *4e 0*4f 12(g h) ;",
    {
      "a = (+2..5(b) +3(c) +2+(d) *0..4(e) *0..4(f) +12((g h)))",
    },
  },
  { "repetitions that are none", "\na = 1b 1*1c *1d 0*1e ;", { "a = (b c ?(d) ?(e))" } },
  {
    "repetitions with zeros in front and with white space",
    "\na = 002*010 b 01*\nc 000*001d ;",
    {
      "a = (+2..10(b) +(c) ?(d))",
    },
  },
  { "a repetition of what is optional", "\na = 2[b] ;", { "a = +2(?(b))" } },
  {
    "ranges of digits and letters",
    "\na = %x30-39 / %d65-90 / %b1100001-1111010 / %x41-46 ;",
    {
      "a = /(<[0-9]> <[A-Z]> <[a-z]> <[A-F]>)",
    },
  },
  {
    "other ranges as they are written",
    "\na = %x21-7E / %x80-FF / %x30-5A / %x5A-41 / %x30-39-41 / %x30-39.41 ;",
    {
      "a = /(<%x21-7E> <%x80-FF> <%x30-5A> <%x5A-41> <%x30-39-41> <%x30-39.41>)",
    },
  },
  {
    "values that are texts",
    "\na = %d13.10 %x47.45.54 %X4a %D9 %B0100000 %x0000000041 ;",
    {
      'a = ("\r\n" "GET" "J" "\t" " " "A")',
    },
  },
  {
    "other values as they are written",
    "\na = %x0 %x7F %xE9 %x41.80 %d1F %b2 %x10000000000000041 ;",
    {
      "a = (<%x0> <%x7F> <%xE9> <%x41.80> <%d1F> <%b2> <%x10000000000000041>)",
    },
  },
  {
    "more alternatives of a rule",
    "\na = b ;\nc = d / e ;\nA =/ f / g ;\nc =/ (h) ;\na =/ i j ;",
    {
      "a = /(b f g (i j))",
      "c = /(d e h)",
    },
  },
  { "more alternatives of the last rule of a name", "\na = b ;\na = [c] ;\na =/ d ;", { "a = b", "a = /(?(c) d)" } },
  {
    "comments",
    "\n; it's \"one\na = b ; x = c ;\n / d;e\n;\nf = g ; %% h ;\ni = j ;  \t\nk = l;",
    {
      "a = /(b d)",
      "f = g",
      "i = j",
      "k = l",
    },
  },
  { "quotes without escapes", '\na = "\\" "it\'s; %% / #quot;" ;', { [[a = ("\" "it's; %% / "")]] } },
  { "a title", '\ntitle "a\\nb" %% c\na = b ;', { "a = b" }, "a\\nb" },
  { "a title with a comment", '\ntitle "a" ; b\na = b ;', { "a = b" }, "a" },
  { "a title without quotes", "\ntitle a; b\na = b ;", { "a = b" }, "a; b" },
  { "comments without text", "\n;\n; b\n;\na = b ;\n;\n;\nc = d\n;\n;", { "a = b", "c = d" } },
  { "names", "\na-1 = b--c- title class ;\ntitle-x = b ;", { "a-1 = (b--c- title class)", "title-x = b" } },
  {
    "styling",
    '\nclassDef x fill:#f00,stroke:red;\na:::x = 2b:::x "c":::x ::icon(fa:d) ;\nclass a x\nstyle a fill:red\n'
      .. 'linkStyle 0 stroke:red\nclick a "https://a.b/c?d=e" "f" _blank\nlink a: b @ c\nA =/ e ;',
    { 'a = /((+2(b) "c") e)' },
  },
}

for _, case in ipairs(ABNF) do
  T["reads ABNF:"][case[1]] = function()
    eq({ outline("railroad-abnf" .. case[2]) }, { case[3], case[4] })
  end
end

T["reads PEG:"] = MiniTest.new_set()

-- { name, what follows the keyword, rules, title }
local PEG = {
  { "a sequence and choices", "\na <- b \"c\" / 'd' / e f ;", { 'a = /((b "c") "d" (e f))' } },
  { "signs after an element", "\na <- b? c* d + (e / f)+ ;", { "a = (?(b) *(c) +(d) +(/(e f)))" } },
  { "predicates", '\na <- &b !c d & "e" !(f g) &(h / i) ;', { 'a = (&(b) !(c) d &("e") !((f g)) &(/(h i)))' } },
  { "a sign after the element of a predicate first", "\na <- !b* (!c)* !(!d) ;", { "a = (!(*(b)) *(!(c)) !(!(d)))" } },
  {
    "any character",
    "\na <- . !. .* b.c ;",
    { "a = (<any character> !(<any character>) *(<any character>) b " .. "<any character> c)" },
  },
  {
    "classes of characters",
    [[

a <- [a-z] [^0-9_]+ [\]\\] ["';#/] [ #93;] [[] !['] ;]],
    {
      [=[a = (<[a-z]> +(<[^0-9_]>) <[\]\\]> <["';#/]> <[ ]]> <[[]> !(<[']>))]=],
    },
  },
  { "comments", "\n# it's \"one\na <- b # ; c\n / d;# e\n# f", { "a = /(b d)" } },
  { "signs of comments in quotes", "\na <- '# %% ;' ;", { 'a = "# %% ;"' } },
  { "escapes", [[

a <- "\n\"" '\'' "\\" ;]], { 'a = ("\n"" "\'" "\\")' } },
  { "rules without white space", "\na<-b;c_d<-e-f/_g;", { "a = b", "c_d = /(e-f _g)" } },
  { "a title", '\ntitle "A \\"b\\"" # c\na <- b ;', { "a = b" }, 'A "b"' },
  {
    "styling",
    '\nclassDef x fill:#f00,stroke:red;\na:::x <- !b:::x? "c":::x*:::x [d]:::x ::icon(fa:d) ;\nclass a x\n'
      .. 'style a fill:red\nclick a "https://a.b/c?d=e" "f" _blank\nlink a: b @ c\nd <- e ;',
    { 'a = (!(?(b)) *("c") <[d]>)', "d = e" },
  },
}

for _, case in ipairs(PEG) do
  T["reads PEG:"][case[1]] = function()
    eq({ outline("railroad-peg" .. case[2]) }, { case[3], case[4] })
  end
end

T["reads the intermediate form"] = function()
  local rules, title = outline([[
railroad title A
a = sequence(terminal("b"), nonterminal('c "d"'), special("e")) ; /* f */
g:::x = choice(optional(nonterminal("h")):::x, zeroOrMore(terminal("%% i")), oneOrMore(terminal("j"))) ;
sequence = sequence(choice(terminal("(*"))) ;
style g fill:red]])
  eq(rules, { 'a = ("b" c "d" ?e?)', 'g = /(?(h) *("%% i") +("j"))', 'sequence = "(*"' })
  eq(title, "A")
end

T["reads every keyword with -beta too"] = function()
  eq(draw("railroad-ebnf-beta\na = b ;"), draw("railroad-ebnf\na = b ;"))
  eq(draw('railroad-beta\na = nonterminal("b") ;'), draw("railroad-ebnf\na = b ;"))
  eq(draw("railroad-abnf-beta\na = b ;"), draw("railroad-ebnf\na = b ;"))
  eq(draw("railroad-peg-beta\na <- b ;"), draw("railroad-ebnf\na = b ;"))
end

T["is an error:"] = MiniTest.new_set()

local MISSING = 'the rule "a" does not end with `;`'

-- { name, source, kind, message }
local ERRORS = {
  {
    "a prose value in ABNF",
    "railroad-abnf\na = b /\n <any octet> ;",
    "unsupported",
    "line 3: prose values (`<...>`) are not supported yet",
  },
  {
    "a text of ABNF that says how its case counts",
    'railroad-abnf\na = [ 2%s"b" ] ;',
    "unsupported",
    'line 2: texts with `%s"` or `%i"` are not supported yet',
  },
  {
    "a repetition of zero times",
    "railroad-abnf\na = b\n 00*0c ;",
    "unsupported",
    "line 3: repetitions of zero times are not supported yet",
  },
  {
    "a repetition of exactly zero times",
    "railroad-abnf\na = 0b ;",
    "unsupported",
    "line 2: repetitions of zero times are not supported yet",
  },
  { "no `;` in ABNF", "railroad-abnf\na = b\nc = d ;", "syntax", "line 2: " .. MISSING .. " at the end of a line" },
  {
    "a `;` of ABNF with a rule after it",
    "railroad-abnf\na = b ; c = d ;\n",
    "syntax",
    "line 2: " .. MISSING .. " at the end of a line",
  },
  {
    "no `;` before more alternatives",
    "railroad-abnf\na = b\na =/ c ;",
    "syntax",
    "line 2: " .. MISSING .. " at the end of a line",
  },
  {
    "more alternatives of no rule",
    "railroad-abnf\na = b ;\nc =/ d ;",
    "syntax",
    'line 3: the rule "c" is not defined before `=/`',
  },
  { "more alternatives in EBNF", "railroad-ebnf\na = b ;\na =/ c ;", "syntax", 'line 3: cannot parse "/ c ;"' },
  { "a repetition of nothing", "railroad-abnf\na = 2* ;", "syntax", 'line 2: cannot parse ";"' },
  { "two repetitions", "railroad-abnf\na = 1* 2b ;", "syntax", 'line 2: cannot parse "2b ;"' },
  { "a repetition from more to less", "railroad-abnf\na = b 5*2c ;", "syntax", 'line 2: cannot parse "5*2c ;"' },
  { "an empty alternative in ABNF", "railroad-abnf\na = b / ;", "syntax", 'line 2: cannot parse ";"' },
  { "single quotes in ABNF", "railroad-abnf\na = 'b' ;", "syntax", "line 2: cannot parse \"'b' ;\"" },
  { "a name with `_` in ABNF", "railroad-abnf\na = b_c ;", "syntax", 'line 2: cannot parse "_c ;"' },
  { "a value without digits", "railroad-abnf\na = %x ;", "syntax", 'line 2: cannot parse "%x ;"' },
  { "another bracket in ABNF", "railroad-abnf\na = [ b ) ;", "syntax", 'line 2: cannot parse ") ;"' },
  { "no `;` in PEG", "railroad-peg\na <- b\nc <- d ;", "syntax", "line 2: " .. MISSING },
  { "`=` in PEG", "railroad-peg\na = b ;", "syntax", 'line 2: cannot parse "a = b ;"' },
  { "a predicate of nothing", "railroad-peg\na <- b ! ;", "syntax", 'line 2: cannot parse ";"' },
  { "two predicates", "railroad-peg\na <- !&b ;", "syntax", 'line 2: cannot parse "&b ;"' },
  { "two signs after an element", "railroad-peg\na <- b?* ;", "syntax", 'line 2: cannot parse "* ;"' },
  { "a class of no characters", "railroad-peg\na <- [] ;", "syntax", 'line 2: cannot parse "[] ;"' },
  { "a class of all characters", "railroad-peg\na <- [^] ;", "syntax", 'line 2: cannot parse "[^] ;"' },
  { "a class that is not closed", "railroad-peg\na <- b [c\\]\n] ;", "syntax", 'line 2: cannot parse "[c\\]"' },
  {
    "a class with a `\\` at the end of its line",
    "railroad-peg\na <- [b\\\n] c ;",
    "syntax",
    'line 2: cannot parse "[b\\"',
  },
  { "an empty choice in PEG", "railroad-peg\na <- / b ;", "syntax", 'line 2: cannot parse "/ b ;"' },
  { "no `;` at the end", "railroad-ebnf\na = b\n  c\n\n%% d", "syntax", "line 3: " .. MISSING },
  { "no `;` before a rule", 'railroad-ebnf\na = "b"\n\nc = d ;', "syntax", "line 2: " .. MISSING },
  { "no `;` before a rule with a class", "railroad-ebnf\na = b\nc:::x ::= d ;", "syntax", "line 2: " .. MISSING },
  { "no `;` in the intermediate form", 'railroad\na = terminal("b")\nc = d ;', "syntax", "line 2: " .. MISSING },
  { "no `;` in brackets", "railroad-ebnf\na = ( b |\nc = d ;", "syntax", "line 2: " .. MISSING },
  { "a rule without an expression", "railroad-ebnf\na = ;", "syntax", 'line 2: cannot parse ";"' },
  { "an empty alternative", "railroad-ebnf\na = b | ;", "syntax", 'line 2: cannot parse ";"' },
  { "a comma at the end", "railroad-ebnf\na = b , ;", "syntax", 'line 2: cannot parse ";"' },
  { "nothing after an exception", "railroad-ebnf\na = b - ;", "syntax", 'line 2: cannot parse ";"' },
  { "a bracket that is not closed", "railroad-ebnf\na =\n[ b ;", "syntax", 'line 3: cannot parse ";"' },
  { "another bracket", "railroad-ebnf\na = ( b ] ;", "syntax", 'line 2: cannot parse "] ;"' },
  { "a text that is not closed", "railroad-ebnf\na = 'b ;", "syntax", 'line 2: cannot parse "\'b ;"' },
  { "a comment that is not closed", "railroad-ebnf\na = b /* ;", "syntax", 'line 2: cannot parse "/* ;"' },
  { "a character of no name", "railroad-ebnf\na = é ;", "syntax", 'line 2: cannot parse "é ;"' },
  { "no `=`", "railroad-ebnf\na b ;", "syntax", 'line 2: cannot parse "a b ;"' },
  {
    "`::=` in the intermediate form",
    'railroad\na ::= terminal("b") ;',
    "syntax",
    'line 2: cannot parse "a ::= terminal("b") …"',
  },
  { "a title below a rule", "railroad-ebnf\na = b ;\ntitle c", "syntax", 'line 3: cannot parse "title c"' },
  {
    "a rule without its `;` before styling",
    "railroad-ebnf\na = b\nstyle a fill:red",
    "syntax",
    'line 2: the rule "a" does not end with `;`',
  },
  {
    "one before a class that is defined",
    "railroad-ebnf\nclassDef c fill:red\na = b\nclass a c;",
    "syntax",
    'line 3: the rule "a" does not end with `;`',
  },
  {
    "one of the intermediate form",
    'railroad\na = terminal("b")\nclick a "http://b"',
    "syntax",
    'line 2: the rule "a" does not end with `;`',
  },
  {
    "`accDescr` that is not closed",
    "railroad-ebnf\naccDescr {\na = b ;",
    "syntax",
    "line 2: `accDescr` is not closed",
  },
  { "an unknown word", 'railroad\na = foo("b") ;', "syntax", 'line 2: cannot parse "foo("b") ;"' },
  { "a name without quotes", "railroad\na = nonterminal(b) ;", "syntax", 'line 2: cannot parse "b) ;"' },
  { "an empty list", "railroad\na = choice() ;", "syntax", 'line 2: cannot parse ") ;"' },
  {
    "two in an option",
    'railroad\na = optional(terminal("b"), terminal("c")) ;',
    "syntax",
    'line 2: cannot parse ", terminal("c")) ;"',
  },
  {
    "a brace right after a directive, whose `%%` starts no other one",
    "railroad-ebnf\n%%{a}%%{b}%% a = b ;\nc = d ;",
    "syntax",
    'line 2: cannot parse "{b}%% a = b ;"',
  },
  {
    "one after two directives with nothing between them",
    "railroad-ebnf\n%%{a}%%%%{b}%% a = ) ;\nc = d ;",
    "syntax",
    'line 2: cannot parse ") ;"',
  },
  { "no rules", "railroad-ebnf\ntitle a\n%% b", "syntax", "the diagram has no rules" },
}

for _, case in ipairs(ERRORS) do
  T["is an error:"][case[1]] = function()
    eq({ draw(case[2]) }, { nil, { kind = case[3], message = case[4] } })
  end
end

T["shows"] = MiniTest.new_set()

T["shows"]["the characters of a terminal that have no shape as escapes"] = function()
  eq(
    draw([[
railroad-ebnf
a = "\n\r\t" "b
c" ;]]),
    { [[a ├── "\n\r\t" ─ "b\nc" ──┤]] }
  )
end

T["shows"]["double quotes in single ones, unless there are both"] = function()
  eq(
    draw([[
railroad-ebnf
a = '"' "'" "\"'" "" ;]]),
    { [[a ├── '"' ─ "'" ─ ""'" ─ "" ──┤]] }
  )
end

T["shows"]["a backslash apart from an escape"] = function()
  eq(
    draw([[
railroad-ebnf
a = "\\n" "\n" "\\" ;]]),
    { [[a ├── "\\n" ─ "\n" ─ "\\" ──┤]] }
  )
end

T["shows"]["what an exception is between"] = function()
  eq(draw('railroad-ebnf\na = "x" ("y" - "z") ;'), { 'a ├── "x" ─ ( ─ "y" ─ - ─ "z" ─ ) ──┤' })
  eq(draw('railroad-ebnf\na = ("x" "y") - "z" ;'), { 'a ├── ( ─ "x" ─ "y" ─ ) ─ - ─ "z" ──┤' })
  eq(
    draw('railroad-ebnf\na = "x" - ("y" - "z") ;'),
    { 'a ├── "x" ─ - ─ ( ─ "y" ─ - ─ "z" ─ ) ──┤' }
  )
  eq(draw('railroad-ebnf\na = "x" - "y" ;'), { 'a ├── "x" ─ - ─ "y" ──┤' })
end

T["shows"]["how often what is repeated comes"] = function()
  eq(draw('railroad-abnf\na = 2*5"b" ;'), {
    'a ├──┬─ "b" ─────┬──┤',
    "     └─◄─ 2..5× ─┘",
  })
  eq(draw('railroad-abnf\na = 3"long enough" 2*"b" ;'), {
    'a ├──┬─ "long enough" ─┬─┬─ "b" ───┬──┤',
    "     └─────◄─ 3× ──────┘ └─◄─ 2+× ─┘",
  })
end

T["shows"]["that what is counted from 0 may be left out"] = function()
  eq(draw('railroad-abnf\na = *5"b" ;'), {
    "     ┌───────────┐",
    'a ├──┼─ "b" ─────┼──┤',
    "     └─◄─ 0..5× ─┘",
  })
end

T["shows"]["ranges and classes of characters without quotes"] = function()
  eq(draw("railroad-abnf\na = %x30-39 %x80-FF ;"), { "a ├── [0-9] ─ %x80-FF ──┤" })
  eq(draw("railroad-peg\na <- [^a-z\\n\t] . ;"), { "a ├── [^a-z\\n\\t] ─ any character ──┤" })
end

T["shows"]["predicates as marks before an item, a sequence in brackets"] = function()
  eq(draw('railroad-peg\na <- !"b" &("c" "d") !"e"* "f" ;'), {
    "                                           ┌───────┐",
    'a ├── ! ─ "b" ─ & ─ ( ─ "c" ─ "d" ─ ) ─ ! ─┼─ "e" ─┼─ "f" ──┤',
    "                                           └───◄───┘",
  })
end

T["shows"]["the title of the diagram rather than the one of the front matter"] = function()
  eq(draw('---\ntitle: A\n---\nrailroad-ebnf\na = "b" ;'), { "      A", 'a ├── "b" ──┤' })
  eq(draw('---\ntitle: A\n---\nrailroad-ebnf\ntitle C\na = "b" ;'), { "      C", 'a ├── "b" ──┤' })
end

T["shows"]["the borders of boxes, the texts and the lines as what they are"] = function()
  local diagram = assert(mermaid.render('railroad-ebnf\na = "b" c* ;', { measure = neovim }))
  local kinds = {}
  for _, chunk in ipairs(diagram.chunks[3]) do
    kinds[#kinds + 1] = { chunk[1], chunk[2] }
  end
  eq(kinds, {
    { "a", "text" },
    { " " },
    { "├──", "edge" },
    { ' "b" ', "text" },
    { "─┼─", "edge" },
    { "┤", "node" },
    { " c ", "text" },
    { "├", "node" },
    { "─┼──┤", "edge" },
  })
end

T["shows"]["wide characters in as many cells as they take"] = function()
  eq(draw('railroad\na = choice(nonterminal("名"), terminal("b")) ;'), {
    "       ┌────┐",
    "a ├──┬─┤ 名 ├─┬──┤",
    "     │ └────┘ │",
    '     └─ "b" ──┘',
  })
end

-- The texts that `node` accepts, as sets of texts of at most `most` items joined by blanks. The tree is an expression
-- as this file writes it: { kind, text or items }.
local function join(left, right, most)
  local found = {}
  for a, count in pairs(left) do
    for b, more in pairs(right) do
      if count + more <= most then
        found[a .. b] = count + more
      end
    end
  end
  return found
end

local function accepted(tree, most)
  local kind, found = tree[1], {}
  if kind == "terminal" or kind == "nonterminal" or kind == "special" then
    return { [tree[2] .. " "] = 1 }
  elseif kind == "choice" then
    for index = 2, #tree do
      for text, count in pairs(accepted(tree[index], most)) do
        found[text] = count
      end
    end
    return found
  elseif kind == "sequence" then
    found[""] = 0
    for index = 2, #tree do
      found = join(found, accepted(tree[index], most), most)
    end
    return found
  end
  local once = accepted(tree[2], most)
  if kind ~= "optional" then
    for _ = 1, most do
      for text, count in pairs(join(once, once, most)) do
        once[text] = count
      end
    end
  end
  once[""] = kind == "one_or_more" and once[""] or 0
  return once
end

-- What the lines of a drawing of one rule connect: the sides of each glyph.
local SIDES = {
  ["─"] = "lr",
  ["◄"] = "lr",
  ["│"] = "ud",
  ["┌"] = "dr",
  ["┐"] = "dl",
  ["└"] = "ur",
  ["┘"] = "ul",
  ["├"] = "udr",
  ["┤"] = "udl",
  ["┬"] = "dlr",
  ["┴"] = "ulr",
  ["┼"] = "udlr",
}
local STEPS = { l = { -1, 0 }, r = { 1, 0 }, u = { 0, -1 }, d = { 0, 1 } }
local BACK = { l = "r", r = "l", u = "d", d = "u" }

-- The texts along all the ways through the drawing of one rule, from one end of the track to the other. A way goes to
-- the right, but on a line with an arrowhead to the left, and never back where it came from.
local function traced(diagram, most)
  local cells = {}
  for y, row in ipairs(diagram.chunks) do
    cells[y] = {}
    for _, chunk in ipairs(row) do
      for _, char in ipairs(neovim.chars(chunk[1])) do
        table.insert(cells[y], { char, chunk[2] })
      end
    end
  end
  -- Whether the line that goes left from a cell has an arrowhead.
  local function returns(x, y)
    repeat
      x = x - 1
      local char = cells[y][x][1]
      if char == "◄" then
        return true
      end
    until char ~= "─"
    return false
  end
  local found, seen = {}, {}
  -- The column where the track ends, right of all else.
  local finish
  local ways = {}
  local function go(x, y, way, text, count)
    local key = table.concat({ x, y, way, text }, " ")
    if not seen[key] then
      seen[key] = true
      ways[#ways + 1] = { x + STEPS[way][1], y + STEPS[way][2], way, text, count }
    end
  end
  for y, row in ipairs(cells) do
    if row[1] and row[1][1] == "a" then
      assert(row[3][1] == "├" and row[#row][1] == "┤", "the track has no ends")
      finish = #row
      go(3, y, "r", "", 0)
    end
  end
  while #ways > 0 do
    local x, y, way, text, count = unpack(table.remove(ways))
    local cell = assert(cells[y] and cells[y][x], ("a line ends at %d, %d"):format(x, y))
    if cell[2] == "node" or cell[2] == "text" then
      assert(way == "r", ("a text at %d, %d is read %s\n%s"):format(x, y, way, table.concat(diagram.lines, "\n")))
      local parts = {}
      local border = cell[2] == "node"
      while cells[y][x][2] ~= "edge" do
        parts[#parts + 1] = cells[y][x][2] == "text" and cells[y][x][1] or ""
        x = x + 1
        if border and cells[y][x][2] == "node" then
          x = x + 1
          break
        end
      end
      if count < most then
        go(x - 1, y, "r", text .. vim.trim(table.concat(parts)) .. " ", count + 1)
      end
    elseif x == finish then
      found[text] = count
    else
      local sides = assert(SIDES[cell[1]], cell[1])
      assert(sides:find(BACK[way]), ("torn at %d, %d"):format(x, y))
      for side in sides:gmatch(".") do
        if side ~= BACK[way] and (side ~= "l" or way == "l" or returns(x, y)) and not (side == "r" and way == "l") then
          go(x, y, side, text, count)
        end
      end
    end
  end
  return found
end

-- An expression in EBNF, in the style of the W3C or of ISO, and in the intermediate form.
local function ebnf(tree, iso)
  local kind = tree[1]
  if kind == "terminal" then
    return tree[2]
  elseif kind == "nonterminal" then
    return tree[2]
  elseif kind == "special" then
    return tree[2]
  end
  local items = {}
  for index = 2, #tree do
    items[index - 1] = ebnf(tree[index], iso)
  end
  if kind == "choice" then
    return "( " .. table.concat(items, " | ") .. " )"
  elseif kind == "sequence" then
    return "( " .. table.concat(items, iso and " , " or " ") .. " )"
  elseif kind == "one_or_more" then
    return "( " .. items[1] .. " )+"
  elseif kind == "optional" then
    return iso and "[" .. items[1] .. "]" or "( " .. items[1] .. " )?"
  end
  return iso and "{" .. items[1] .. "}" or "( " .. items[1] .. " )*"
end

local WORDS = { optional = "optional", zero_or_more = "zeroOrMore", one_or_more = "oneOrMore" }

local function intermediate(tree)
  local kind = tree[1]
  if kind == "terminal" then
    return "terminal(" .. tree[2] .. ")"
  elseif kind == "nonterminal" then
    return 'nonterminal("' .. tree[2] .. '")'
  elseif kind == "special" then
    return 'special("' .. tree[2]:sub(3, -3) .. '")'
  end
  local items = {}
  for index = 2, #tree do
    items[index - 1] = intermediate(tree[index])
  end
  return (WORDS[kind] or kind) .. "(" .. table.concat(items, ", ") .. ")"
end

-- An expression in ABNF or in PEG, or nil when it has a special sequence, which they cannot say.
local function abnf(tree)
  local kind = tree[1]
  if kind == "special" then
    return nil
  elseif kind == "terminal" or kind == "nonterminal" then
    return tree[2]
  end
  local items = {}
  for index = 2, #tree do
    local item = abnf(tree[index])
    if not item then
      return nil
    end
    items[index - 1] = item
  end
  if kind == "optional" then
    return "[ " .. items[1] .. " ]"
  end
  local sign = kind == "zero_or_more" and "*" or kind == "one_or_more" and "1*" or ""
  return sign .. "( " .. table.concat(items, kind == "choice" and " / " or " ") .. " )"
end

local SIGNS = { optional = "?", zero_or_more = "*", one_or_more = "+" }

local function peg(tree)
  local kind = tree[1]
  if kind == "special" then
    return nil
  elseif kind == "terminal" or kind == "nonterminal" then
    return tree[2]
  end
  local items = {}
  for index = 2, #tree do
    local item = peg(tree[index])
    if not item then
      return nil
    end
    items[index - 1] = item
  end
  return "( " .. table.concat(items, kind == "choice" and " / " or " ") .. " )" .. (SIGNS[kind] or "")
end

-- Draw `tree` from all forms, which must give one drawing, and follow the ways through it.
local function check(tree, most)
  local source = "railroad\na = " .. intermediate(tree) .. " ;"
  local diagram = assert(mermaid.render(source, { measure = neovim }))
  eq(draw("railroad-ebnf\na = " .. ebnf(tree) .. " ;"), diagram.lines)
  eq(draw("railroad-ebnf\na = " .. ebnf(tree, true) .. " ;"), diagram.lines)
  if abnf(tree) then
    eq(draw("railroad-abnf\na = " .. abnf(tree) .. " ;"), diagram.lines)
    eq(draw("railroad-peg\na <- " .. peg(tree) .. " ;"), diagram.lines)
  end
  eq({ source, traced(diagram, most) }, { source, accepted(tree, most) })
end

T["every way through"] = MiniTest.new_set()

T["every way through"]["a rule of all kinds, nested two deep, is one of the grammar"] = function()
  local a, b, c, d = { "terminal", '"a"' }, { "nonterminal", "b" }, { "terminal", '"c"' }, { "nonterminal", "d" }
  check({
    "sequence",
    { "choice", { "sequence", a, { "optional", b } }, { "one_or_more", c } },
    { "zero_or_more", { "choice", d, a } },
    { "optional", { "one_or_more", { "sequence", c, d } } },
  }, 5)
end

T["every way through"]["rules made at random is one of the grammar, in every form"] = function()
  -- The same numbers in every run.
  local seed = 41
  local function random(most)
    seed = (seed * 16807) % 2147483647
    return seed % most + 1
  end
  local leaves = {
    { "terminal", '"a"' },
    { "terminal", '"longer"' },
    { "nonterminal", "b" },
    { "nonterminal", "name" },
    { "special", "? c ?" },
  }
  local groups = { "sequence", "choice", "optional", "zero_or_more", "one_or_more" }
  local function grow(depth)
    if depth == 0 or random(4) == 1 then
      return leaves[random(#leaves)]
    end
    local kind = groups[random(#groups)]
    ---@type any[]
    local tree = { kind }
    for _ = 1, (kind == "sequence" or kind == "choice") and 1 + random(2) or 1 do
      tree[#tree + 1] = grow(depth - 1)
    end
    return tree
  end
  for _ = 1, 300 do
    check(grow(4), 3)
  end
end

T["draws the grammar of the documentation alike in both forms"] = function()
  local function sample(example)
    for _, item in ipairs(require("tests.diagram_samples")) do
      if item.docs and item.docs.type == "railroad" and item.docs.example == example then
        return item.source:gsub("title [^\n]*", "")
      end
    end
  end
  -- Example 14 has the rules of example 8.
  eq(draw((sample(8))), draw((sample(14))))
end

T["draws one grammar alike in EBNF, ABNF and PEG"] = function()
  local drawn = draw([[
railroad-ebnf
number = [ sign ] digit+ ( "." digit* )? ;
sign = "+" | "-" ;
line = number "\r\n" ;]])
  assert(drawn, "the grammar is not drawn")
  eq(
    draw([[
railroad-abnf
number = [ sign ] 1*digit [ "." *digit ] ;
sign = "+" ;
sign =/ %x2D ;
line = number %d13.10 ;]]),
    drawn
  )
  eq(
    draw([[
railroad-peg
number <- sign? digit+ ("." digit*)? ;
sign <- "+" / "-" ;
line <- number "\r\n" ;]]),
    drawn
  )
  eq(draw("railroad-abnf\na = %x30-39 / %x61-7A ;"), draw("railroad-peg\na <- [0-9] / [a-z] ;"))
end

T["limits"] = MiniTest.new_set()

T["limits"]["the items, the nesting, the rows and the columns"] = function()
  local function refused(source, limits)
    local _, err = draw(source, limits)
    return err and err.kind .. ": " .. err.message
  end
  local a = "railroad-ebnf\na = %s ;"
  eq(refused(a:format(("b | "):rep(1000) .. "b")), "too_large: too large to draw (1001 items)")
  eq(refused(a:format(("("):rep(31) .. "b" .. (")"):rep(31))), "too_large: too large to draw (nested 31 deep)")
  eq(refused(a:format("b" .. ("*"):rep(31))), "too_large: too large to draw (nested 31 deep)")
  eq(refused("railroad\na = " .. ("optional("):rep(100000)), "too_large: too large to draw (nested 31 deep)")
  eq(refused(a:format(('"b" | '):rep(1000 - 1) .. "b")), "too_large: too large to draw (1002 rows)")
  eq(refused(a:format('"' .. ("b"):rep(700) .. '"')), "too_large: too large to draw (712 columns)")
  eq(refused(a:format("b" .. ("*"):rep(30))), nil)
  eq(refused("railroad-abnf\na = " .. ("["):rep(100000)), "too_large: too large to draw (nested 31 deep)")
  eq(refused("railroad-peg\na <- " .. ("!("):rep(100000)), "too_large: too large to draw (nested 31 deep)")
  eq(
    refused("railroad-peg\na <- " .. ("!("):rep(31) .. "b" .. (")"):rep(31)),
    "too_large: too large to draw (nested 31 deep)"
  )
  eq(refused("railroad-abnf\na = b ;" .. ("\na =/ b ;"):rep(1000)), "too_large: too large to draw (1001 items)")
  eq(
    refused("railroad-abnf\na = b ;\na =/ [b] ;", { railroad = { depth = 1 } }),
    "too_large: too large to draw (nested 2 deep)"
  )
  eq(refused("railroad-abnf\na = " .. ("9"):rep(700) .. "b ;"), "too_large: too large to draw (717 columns)")
end

T["limits"]["reads long sources in linear time"] = function()
  local sources = {
    "railroad-ebnf\na = " .. ("b "):rep(50000) .. ";",
    "railroad-ebnf\n" .. ("%%{ a\n"):rep(50000) .. "a = b ;",
    "railroad-ebnf\na = b" .. (" ?"):rep(50000) .. ";",
    "railroad-ebnf\n" .. ("a = b ;\n"):rep(50000),
    "railroad-ebnf\na = b " .. ("(* c *) "):rep(50000) .. ";",
    "railroad-ebnf\na = ? " .. ("#35;"):rep(20000) .. " ? ;",
    "railroad-abnf\na = b ;" .. ("\na =/ b ;"):rep(50000),
    "railroad-abnf\na = b" .. ("\n; c"):rep(50000) .. "\n;",
    "railroad-abnf\na = b" .. (";"):rep(50000),
    "railroad-abnf\na = b ;" .. ("\n"):rep(50000),
    "railroad-abnf\na = %x41" .. (".41"):rep(50000) .. " ;",
    "railroad-abnf\na = " .. ("9"):rep(50000) .. "*b ;",
    "railroad-abnf\na = " .. ("0"):rep(100000) .. "1b ;",
    "railroad-abnf\na = " .. ("0"):rep(100000) .. "*" .. ("0"):rep(100000) .. "1b ;",
    "railroad-peg\na <- b" .. ("# c\n"):rep(50000) .. ";",
    "railroad-peg\na <- [" .. ("\\]"):rep(50000) .. "] ;",
    "railroad-peg\na <- " .. ("[b"):rep(50000) .. ";",
  }
  for index, source in ipairs(sources) do
    local start = vim.uv.hrtime()
    draw(source)
    local seconds = (vim.uv.hrtime() - start) / 1e9
    eq({ index, seconds < 5 }, { index, true })
  end
end

return T
