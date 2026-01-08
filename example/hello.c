#include <stdio.h>

int main(int argc, char **argv) {
    printf("Hello from BEF!\n");
    for (int i = 1; i < argc; ++i) {
        printf("arg %d: %s\n", i, argv[i]);
    }
    return 0;
}
