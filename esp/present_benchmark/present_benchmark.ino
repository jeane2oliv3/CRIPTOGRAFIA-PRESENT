#include <Arduino.h>

// --- Constantes e Tabelas do PRESENT (mantidas) ---
uint8_t S[] = {0xC, 0x5, 0x6, 0xB, 0x9, 0x0, 0xA, 0xD, 0x3, 0xE, 0xF, 0x8, 0x4, 0x7, 0x1, 0x2};
uint8_t P[] = {0, 16, 32, 48, 1, 17, 33, 49, 2, 18, 34, 50, 3, 19, 35, 51,
               4, 20, 36, 52, 5, 21, 37, 53, 6, 22, 38, 54, 7, 23, 39, 55,
               8, 24, 40, 56, 9, 25, 41, 57, 10, 26, 42, 58, 11, 27, 43, 59,
               12, 28, 44, 60, 13, 29, 45, 61, 14, 30, 46, 62, 15, 31, 47, 63};

uint8_t Sbox(uint8_t input) { return S[input]; }

void generateSubkeys(uint64_t keyHigh, uint16_t keyLow, uint64_t* subKeys) {
    subKeys[0] = keyHigh;
    for (int i = 1; i < 32; i++) {
        uint64_t temp1 = keyHigh, temp2 = keyLow;
        keyHigh = (keyHigh << 61) | (temp2 << 45) | (temp1 >> 19);
        keyLow = ((temp1 >> 3) & 0xFFFF);
        uint8_t temp = Sbox(keyHigh >> 60);
        keyHigh = keyHigh & 0x0FFFFFFFFFFFFFFFLL;
        keyHigh = keyHigh | (((uint64_t)temp) << 60);
        keyLow = keyLow ^ ((i & 0x01) << 15);
        keyHigh = keyHigh ^ (i >> 1);
        subKeys[i] = keyHigh;
    }
}

uint64_t permute(uint64_t source) {
    uint64_t permutation = 0;
    for (int i = 0; i < 64; i++) {
        int distance = 63 - i;
        permutation = permutation | ((source >> distance & 0x1) << (63 - P[i]));
    }
    return permutation;
}

uint64_t encrypt_block(uint64_t plaintext, uint64_t* subkeys) {
    uint64_t state = plaintext;
    for (int i = 0; i < 31; i++) {
        state = state ^ subkeys[i];
        uint64_t temp_state = 0;
        for (int j = 0; j < 16; j++) {
            uint8_t nibble = (state >> (4 * (15 - j))) & 0xF;
            temp_state = (temp_state << 4) | Sbox(nibble);
        }
        state = permute(temp_state);
    }
    state = state ^ subkeys[31];
    return state;
}

// --- CORREÇÃO PRINCIPAL: Forçar execução e medição real ---
void setup() {
    Serial.begin(115200);
    delay(2000);

    uint64_t plaintext = 0x0000000000000000;
    uint64_t key_high = 0x0000000000000000;
    uint16_t key_low = 0x0000;

    uint64_t subkeys[32];
    generateSubkeys(key_high, key_low, subkeys);

    const int NUM_ITERACOES = 10000;
    uint64_t tempo_inicio, tempo_fim;
    volatile uint64_t ciphertext_final = 0; // VOLATILE é fundamental!

    Serial.println("Iniciando benchmark do PRESENT-80 no ESP32...");
    Serial.printf("Número de iterações: %d\n", NUM_ITERACOES);

    tempo_inicio = esp_timer_get_time();

    for (int i = 0; i < NUM_ITERACOES; i++) {
        ciphertext_final = encrypt_block(plaintext, subkeys);
        // Essa atribuição a uma variável volatile força o compilador a manter a chamada
        // O compilador não pode otimizar porque volatile diz que a variável pode mudar externamente
    }

    tempo_fim = esp_timer_get_time();
    uint64_t tempo_total = tempo_fim - tempo_inicio;

    double latencia_media_us = (double)tempo_total / NUM_ITERACOES;
    double throughput_mbps = (64.0 / latencia_media_us);

    Serial.println("--- RESULTADOS DO BENCHMARK ---");
    Serial.printf("Tempo total para %d cifragens: %lld us\n", NUM_ITERACOES, tempo_total);
    Serial.printf("Latência média por bloco: %.3f us\n", latencia_media_us);
    Serial.printf("Throughput: %.3f Mbps\n", throughput_mbps);
    Serial.printf("Ciphertext do último bloco (deve ser 5579C1387B228445): %016llX\n", ciphertext_final);
    Serial.println("-------------------------------");
}

void loop() {}