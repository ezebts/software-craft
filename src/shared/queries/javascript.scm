(function_declaration name: (identifier) @name) @def
(class_declaration name: (identifier) @name) @def
(method_definition name: (property_identifier) @name) @def
(program (lexical_declaration (variable_declarator name: (identifier) @name)) @def)
(program (variable_declaration (variable_declarator name: (identifier) @name)) @def)
(program (export_statement (lexical_declaration (variable_declarator name: (identifier) @name))) @def)
(program (export_statement (variable_declaration (variable_declarator name: (identifier) @name))) @def)