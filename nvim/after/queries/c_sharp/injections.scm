;; extends
;; Supports // lang=..., //language=..., /* lang=... */ and // lang...=... directives
;; for sql, json, xml and regex strings in C#.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;SQL;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

; // lang=sql
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (string_literal
        (string_literal_content) @injection.content))))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*sql%s*[*/]*$")
(#set! injection.language "sql")
)

; // lang=sql
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (string_literal
        (string_literal_content) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*sql%s*[*/]*$")
(#set! injection.language "sql")
)

; // lang=sql
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (verbatim_string_literal) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*sql%s*[*/]*$")
(#set! injection.language "sql")
(#offset! @injection.content 0 2 0 -1)
)

; // lang=sql
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (verbatim_string_literal) @injection.content))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*sql%s*[*/]*$")
(#set! injection.language "sql")
(#offset! @injection.content 0 2 0 -1)
)

; // lang=sql
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (raw_string_literal
        (raw_string_content) @injection.content))))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*sql%s*[*/]*$")
(#set! injection.language "sql")
)

; // lang=sql
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (raw_string_literal
        (raw_string_content) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*sql%s*[*/]*$")
(#set! injection.language "sql")
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;JSON;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

; // lang=json
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (string_literal
        (string_literal_content) @injection.content))))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*json%s*[*/]*$")
(#set! injection.language "json")
)

; // lang=json
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (string_literal
        (string_literal_content) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*json%s*[*/]*$")
(#set! injection.language "json")
)

; // lang=json
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (verbatim_string_literal) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*json%s*[*/]*$")
(#set! injection.language "json")
(#offset! @injection.content 0 2 0 -1)
)

; // lang=json
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (verbatim_string_literal) @injection.content))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*json%s*[*/]*$")
(#set! injection.language "json")
(#offset! @injection.content 0 2 0 -1)
)

; // lang=json
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (raw_string_literal
        (raw_string_content) @injection.content))))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*json%s*[*/]*$")
(#set! injection.language "json")
)

; // lang=json
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (raw_string_literal
        (raw_string_content) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*json%s*[*/]*$")
(#set! injection.language "json")
)

; // lang=json
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (interpolated_string_expression
        (string_content) @injection.content))))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*json%s*[*/]*$")
(#set! injection.language "json")
(#set! injection.combined)
)

; // lang=json
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (interpolated_string_expression
        (string_content) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*json%s*[*/]*$")
(#set! injection.language "json")
(#set! injection.combined)
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;XML;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

; // lang=xml
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (string_literal) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*xml%s*[*/]*$")
(#set! injection.language "xml")
(#offset! @injection.content 0 1 0 -1)
(#set! injection.include-children)
)

; // lang=xml
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (string_literal) @injection.content))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*xml%s*[*/]*$")
(#set! injection.language "xml")
(#offset! @injection.content 0 1 0 -1)
(#set! injection.include-children)
)

; // lang=xml
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (verbatim_string_literal) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*xml%s*[*/]*$")
(#set! injection.language "xml")
(#offset! @injection.content 0 2 0 -1)
)

; // lang=xml
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (verbatim_string_literal) @injection.content))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*xml%s*[*/]*$")
(#set! injection.language "xml")
(#offset! @injection.content 0 2 0 -1)
)

; // lang=xml
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (raw_string_literal
        (raw_string_content) @injection.content))))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*xml%s*[*/]*$")
(#set! injection.language "xml")
)

; // lang=xml
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (raw_string_literal
        (raw_string_content) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*xml%s*[*/]*$")
(#set! injection.language "xml")
)

; // lang=xml
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (interpolated_string_expression
        (string_content) @injection.content))))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*xml%s*[*/]*$")
(#set! injection.language "xml")
(#set! injection.combined)
)

; // lang=xml
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (interpolated_string_expression
        (string_content) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*xml%s*[*/]*$")
(#set! injection.language "xml")
(#set! injection.combined)
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;REGEX;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

; // lang=regex
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (string_literal
        (string_literal_content) @injection.content))))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*regex%s*[*/]*$")
(#set! injection.language "regex")
)

; // lang=regex
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (string_literal
        (string_literal_content) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*regex%s*[*/]*$")
(#set! injection.language "regex")
)

; // lang=regex
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (verbatim_string_literal) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*regex%s*[*/]*$")
(#set! injection.language "regex")
(#offset! @injection.content 0 2 0 -1)
)

; // lang=regex
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (verbatim_string_literal) @injection.content))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*regex%s*[*/]*$")
(#set! injection.language "regex")
(#offset! @injection.content 0 2 0 -1)
)

; // lang=regex
(
(comment) @comment
.
(_
  (variable_declaration
    (variable_declarator
      (raw_string_literal
        (raw_string_content) @injection.content))))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*regex%s*[*/]*$")
(#set! injection.language "regex")
)

; // lang=regex
(
(comment) @comment
.
(expression_statement
  (assignment_expression
    (raw_string_literal
        (raw_string_content) @injection.content)))

(#lua-match? @comment "^/[/*]%s*lang%a*%s*=%s*regex%s*[*/]*$")
(#set! injection.language "regex")
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;ATTRIBUTES;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

; [GeneratedRegex(@"\d+")] / [GeneratedRegexAttribute(@"\d+")]
(
(attribute
  [(identifier) @attr
   (qualified_name (identifier) @attr)]
  (attribute_argument_list
    (attribute_argument
      (verbatim_string_literal) @injection.content)))

(#lua-match? @attr "^GeneratedRegex")
(#set! injection.language "regex")
(#offset! @injection.content 0 2 0 -1)
)

; [GeneratedRegex("\d+")]
(
(attribute
  [(identifier) @attr
   (qualified_name (identifier) @attr)]
  (attribute_argument_list
    (attribute_argument
      (string_literal
        (string_literal_content) @injection.content))))

(#lua-match? @attr "^GeneratedRegex")
(#set! injection.language "regex")
)

; [GeneratedRegex("""\d+""")]
(
(attribute
  [(identifier) @attr
   (qualified_name (identifier) @attr)]
  (attribute_argument_list
    (attribute_argument
      (raw_string_literal
        (raw_string_content) @injection.content))))

(#lua-match? @attr "^GeneratedRegex")
(#set! injection.language "regex")
)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;REGEX CALLS;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

; new Regex(pattern)
(
(object_creation_expression
  [(identifier) @type
   (qualified_name) @type]
  (argument_list
    .
    (argument
      (string_literal
              (string_literal_content) @injection.content))))

(#lua-match? @type "Regex$")
(#set! injection.language "regex")

)

; Regex.Method(input, pattern)
(
(invocation_expression
  (member_access_expression
    [(identifier) @type
     (qualified_name) @type]
    (identifier) @method)
  (argument_list
    .
    (argument)
    .
    (argument
      (string_literal
              (string_literal_content) @injection.content))))

(#lua-match? @type "Regex$")
(#any-of? @method "IsMatch" "Match" "Matches" "Split" "Replace" "Count" "EnumerateMatches")
(#set! injection.language "regex")

)

; new Regex(pattern)
(
(object_creation_expression
  [(identifier) @type
   (qualified_name) @type]
  (argument_list
    .
    (argument
      (verbatim_string_literal) @injection.content)))

(#lua-match? @type "Regex$")
(#set! injection.language "regex")
(#offset! @injection.content 0 2 0 -1)
)

; Regex.Method(input, pattern)
(
(invocation_expression
  (member_access_expression
    [(identifier) @type
     (qualified_name) @type]
    (identifier) @method)
  (argument_list
    .
    (argument)
    .
    (argument
      (verbatim_string_literal) @injection.content)))

(#lua-match? @type "Regex$")
(#any-of? @method "IsMatch" "Match" "Matches" "Split" "Replace" "Count" "EnumerateMatches")
(#set! injection.language "regex")
(#offset! @injection.content 0 2 0 -1)
)

; new Regex(pattern)
(
(object_creation_expression
  [(identifier) @type
   (qualified_name) @type]
  (argument_list
    .
    (argument
      (raw_string_literal
              (raw_string_content) @injection.content))))

(#lua-match? @type "Regex$")
(#set! injection.language "regex")

)

; Regex.Method(input, pattern)
(
(invocation_expression
  (member_access_expression
    [(identifier) @type
     (qualified_name) @type]
    (identifier) @method)
  (argument_list
    .
    (argument)
    .
    (argument
      (raw_string_literal
              (raw_string_content) @injection.content))))

(#lua-match? @type "Regex$")
(#any-of? @method "IsMatch" "Match" "Matches" "Split" "Replace" "Count" "EnumerateMatches")
(#set! injection.language "regex")

)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;JSON CALLS;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

; JsonSerializer.Deserialize(json)
(
(invocation_expression
  (member_access_expression
    [(identifier) @type
     (qualified_name) @type
     (member_access_expression) @type]
    [(identifier) @method
     (generic_name
       (identifier) @method)])
  (argument_list
    .
    (argument
      (string_literal
              (string_literal_content) @injection.content))))

(#lua-match? @type "JsonSerializer$")
(#eq? @method "Deserialize")
(#set! injection.language "json")

)

; JsonSerializer.Deserialize(json)
(
(invocation_expression
  (member_access_expression
    [(identifier) @type
     (qualified_name) @type
     (member_access_expression) @type]
    [(identifier) @method
     (generic_name
       (identifier) @method)])
  (argument_list
    .
    (argument
      (verbatim_string_literal) @injection.content)))

(#lua-match? @type "JsonSerializer$")
(#eq? @method "Deserialize")
(#set! injection.language "json")
(#offset! @injection.content 0 2 0 -1)
)

; JsonSerializer.Deserialize(json)
(
(invocation_expression
  (member_access_expression
    [(identifier) @type
     (qualified_name) @type
     (member_access_expression) @type]
    [(identifier) @method
     (generic_name
       (identifier) @method)])
  (argument_list
    .
    (argument
      (raw_string_literal
              (raw_string_content) @injection.content))))

(#lua-match? @type "JsonSerializer$")
(#eq? @method "Deserialize")
(#set! injection.language "json")

)

; JsonDocument.Parse(json)
(
(invocation_expression
  (member_access_expression
    [(identifier) @type
     (qualified_name) @type
     (member_access_expression) @type]
    [(identifier) @method
     (generic_name
       (identifier) @method)])
  (argument_list
    .
    (argument
      (string_literal
              (string_literal_content) @injection.content))))

(#lua-match? @type "JsonDocument$")
(#eq? @method "Parse")
(#set! injection.language "json")

)

; JsonDocument.Parse(json)
(
(invocation_expression
  (member_access_expression
    [(identifier) @type
     (qualified_name) @type
     (member_access_expression) @type]
    [(identifier) @method
     (generic_name
       (identifier) @method)])
  (argument_list
    .
    (argument
      (verbatim_string_literal) @injection.content)))

(#lua-match? @type "JsonDocument$")
(#eq? @method "Parse")
(#set! injection.language "json")
(#offset! @injection.content 0 2 0 -1)
)

; JsonDocument.Parse(json)
(
(invocation_expression
  (member_access_expression
    [(identifier) @type
     (qualified_name) @type
     (member_access_expression) @type]
    [(identifier) @method
     (generic_name
       (identifier) @method)])
  (argument_list
    .
    (argument
      (raw_string_literal
              (raw_string_content) @injection.content))))

(#lua-match? @type "JsonDocument$")
(#eq? @method "Parse")
(#set! injection.language "json")

)

; JsonNode.Parse(json)
(
(invocation_expression
  (member_access_expression
    [(identifier) @type
     (qualified_name) @type
     (member_access_expression) @type]
    [(identifier) @method
     (generic_name
       (identifier) @method)])
  (argument_list
    .
    (argument
      (string_literal
              (string_literal_content) @injection.content))))

(#lua-match? @type "JsonNode$")
(#eq? @method "Parse")
(#set! injection.language "json")

)

; JsonNode.Parse(json)
(
(invocation_expression
  (member_access_expression
    [(identifier) @type
     (qualified_name) @type
     (member_access_expression) @type]
    [(identifier) @method
     (generic_name
       (identifier) @method)])
  (argument_list
    .
    (argument
      (verbatim_string_literal) @injection.content)))

(#lua-match? @type "JsonNode$")
(#eq? @method "Parse")
(#set! injection.language "json")
(#offset! @injection.content 0 2 0 -1)
)

; JsonNode.Parse(json)
(
(invocation_expression
  (member_access_expression
    [(identifier) @type
     (qualified_name) @type
     (member_access_expression) @type]
    [(identifier) @method
     (generic_name
       (identifier) @method)])
  (argument_list
    .
    (argument
      (raw_string_literal
              (raw_string_content) @injection.content))))

(#lua-match? @type "JsonNode$")
(#eq? @method "Parse")
(#set! injection.language "json")

)
