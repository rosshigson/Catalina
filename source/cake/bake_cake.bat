cd src

rmdir /s /q propeller-catalina

set OPTIONS=-target=propeller-catalina -DSTANDARD_ALTERNATIVE -D__CATALINA__ -D__CATALYST__ -D__INT_BOOL__ -DTEST

cake %OPTIONS% json.c
cake %OPTIONS% token.c
cake %OPTIONS% fp_to_string.c
cake %OPTIONS% hashmap.c
cake %OPTIONS% console.c
cake %OPTIONS% tokenizer.c
cake %OPTIONS% osstream.c
cake %OPTIONS% fs.c
cake %OPTIONS% options.c
cake %OPTIONS% integer128.c
cake %OPTIONS% object.c
cake %OPTIONS% expressions.c
cake %OPTIONS% pre_expressions.c
cake %OPTIONS% parser.c
cake %OPTIONS% compile.c
cake %OPTIONS% defer.c
cake %OPTIONS% codegen.c
cake %OPTIONS% flow_alternative.c
cake %OPTIONS% flow_branch.c
cake %OPTIONS% flow.c
cake %OPTIONS% error.c
cake %OPTIONS% target.c
cake %OPTIONS% type.c
cake %OPTIONS% main.c

cd ..
