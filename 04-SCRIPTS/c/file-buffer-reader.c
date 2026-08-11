/* Exercice source-to-binary : lire un fichier dans un buffer, sans l'exécuter. */
#include <stdio.h>
#include <stdlib.h>

int main(int argc, char *argv[]) {
    if (argc != 2) {
        fprintf(stderr, "Usage: %s <file>\n", argv[0]);
        return EXIT_FAILURE;
    }

    FILE *input = fopen(argv[1], "rb");
    if (input == NULL) {
        perror("fopen");
        return EXIT_FAILURE;
    }
    if (fseek(input, 0, SEEK_END) != 0) {
        perror("fseek");
        fclose(input);
        return EXIT_FAILURE;
    }

    long file_size = ftell(input);
    if (file_size < 0 || fseek(input, 0, SEEK_SET) != 0) {
        perror("ftell/fseek");
        fclose(input);
        return EXIT_FAILURE;
    }

    size_t size = (size_t)file_size;
    unsigned char *buffer = malloc(size == 0 ? 1 : size);
    if (buffer == NULL) {
        perror("malloc");
        fclose(input);
        return EXIT_FAILURE;
    }

    size_t bytes_read = fread(buffer, 1, size, input);
    if (bytes_read != size || fclose(input) != 0) {
        fprintf(stderr, "Lecture incomplète ou fermeture impossible.\n");
        free(buffer);
        return EXIT_FAILURE;
    }

    printf("%s lu : %zu octets.\n", argv[1], bytes_read);
    free(buffer);
    return EXIT_SUCCESS;
}
