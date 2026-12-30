module main

import json2
import strings

fn test_fixed_array_zero_padding_for_scalar_types() {
	cases := {
		'float32': '[f32(1.5),0.0,0.0]!'
		'bool':    '[bool(true),false,false]!'
		'int64':   '[i64(7),0,0]!'
		'string':  "['hi','','']!"
		'rune':    '[rune(`a`),`\\0`,`\\0`]!'
	}
	for go_type, expected in cases {
		mut app := App{
			sb: strings.new_builder(128)
		}
		first_val := match go_type {
			'float32' { Expr(BasicLit{ kind: 'FLOAT', value: '1.5' }) }
			'bool' { Expr(BasicLit{ kind: 'INT', value: 'true' }) }
			'string' { Expr(BasicLit{ kind: 'STRING', value: '"hi"' }) }
			'rune' { Expr(BasicLit{ kind: 'CHAR', value: "'a'" }) }
			else { Expr(BasicLit{ kind: 'INT', value: '7' }) }
		}
		lit := CompositeLit{
			typ:  &Expr(ArrayType{
				len: &Expr(BasicLit{
					kind:  'INT'
					value: '3'
				})
				elt: &Expr(Ident{
					name: go_type
				})
			})
			elts: [first_val]
		}
		app.array_init(lit)
		assert app.sb.str() == expected, '${go_type}: got ${app.sb.str()}'
	}
}

fn test_sparse_array_default_matches_element_type() {
	mut app := App{
		sb: strings.new_builder(128)
	}
	lit := CompositeLit{
		typ:  &Expr(ArrayType{
			len: &Expr(InvalidExpr{})
			elt: &Expr(Ident{
				name: 'string'
			})
		})
		elts: [
			Expr(KeyValueExpr{
				key:   &Expr(BasicLit{
					kind:  'INT'
					value: '0X2'
				})
				value: &Expr(BasicLit{
					kind:  'STRING'
					value: '"two"'
				})
			}),
		]
	}
	app.array_init(lit)
	got := app.sb.str()
	assert got == "[]string{len: 3, init: match index {0X2 { 'two' } else { '' }}}", got
}

fn test_map_slice_value_casts_first_numeric_element() {
	mut app := App{
		sb: strings.new_builder(128)
	}
	lit := CompositeLit{
		typ:  &Expr(MapType{
			key: &Expr(Ident{
				name: 'string'
			})
			val: &MapVal(ArrayType{
				len: &Expr(InvalidExpr{})
				elt: &Expr(Ident{
					name: 'int'
				})
			})
		})
		elts: [
			Expr(KeyValueExpr{
				key:   &Expr(BasicLit{
					kind:  'STRING'
					value: '"nums"'
				})
				value: &Expr(CompositeLit{
					typ:  &Expr(InvalidExpr{})
					elts: [
						Expr(BasicLit{
							kind:  'INT'
							value: '1'
						}),
						Expr(BasicLit{
							kind:  'INT'
							value: '2'
						}),
					]
				})
			}),
		]
	}
	app.map_init(lit)
	got := app.sb.str()
	assert got.contains("'nums': [isize(1), 2]"), got
}

fn test_required_imports_are_emitted_deterministically_sorted() {
	mut app := App{
		sb: strings.new_builder(128)
	}
	app.require_import('strings')
	app.require_import('math')
	app.require_import('arrays')
	go_file := GoFile{
		package_name: Ident{
			name: 'main'
		}
	}
	out := app.generate_v_code(go_file)
	assert out.contains('import arrays\nimport math\nimport strings\n'), out
}

fn test_json_ast_composite_lit_pipeline() ! {
	ast_json := '{"Name":{"_type":"Ident","Name":"main"},"Decls":[{"_type":"FuncDecl","Doc":{"List":[]},"Recv":{"List":[]},"Name":{"_type":"Ident","Name":"build"},"Type":{"_type":"FuncType","Params":{"List":[]},"Results":{"List":[]}},"Body":{"_type":"BlockStmt","List":[{"_type":"AssignStmt","Lhs":[{"_type":"Ident","Name":"flags"}],"Tok":":=","Rhs":[{"_type":"CompositeLit","Type":{"_type":"ArrayType","Len":{"_type":"BasicLit","Kind":"INT","Value":"3"},"Elt":{"_type":"Ident","Name":"bool"}},"Elts":[{"_type":"Ident","Name":"true"}]}]}]}}]}'
	go_file := json2.decode[GoFile](ast_json)!
	mut app := App{
		sb: strings.new_builder(256)
	}
	out := app.generate_v_code(go_file)
	assert out.contains('[bool(true),false,false]!'), out
}
