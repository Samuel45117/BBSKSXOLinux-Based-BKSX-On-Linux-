#include <stdio.h>
#include <string.h>
#include <stdlib.h>

// simples calculadora que recebe: add 1 2  -> 3
int main(int argc, char **argv) {
    if (argc < 2) {
        printf("Usage: calc <op> <a> <b>\nops: add sub mul div\n");
        return 1;
    }
    const char *op = argv[1];
    if (argc < 4) {
        printf("Insira dois operandos\n");
        return 1;
    }
    double a = atof(argv[2]);
    double b = atof(argv[3]);
    if (strcmp(op, "add") == 0) printf("%g\n", a + b);
    else if (strcmp(op, "sub") == 0) printf("%g\n", a - b);
    else if (strcmp(op, "mul") == 0) printf("%g\n", a * b);
    else if (strcmp(op, "div") == 0) {
        if (b == 0) { printf("div by zero\n"); return 2; }
        printf("%g\n", a / b);
    } else {
        printf("Operador desconhecido: %s\n", op);
        return 2;
    }
    return 0;
}
