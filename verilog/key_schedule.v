`timescale 1ns / 1ps

module key_schedule (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        load_key,
    input  wire        update_key,
    input  wire [4:0]  round_counter,
    input  wire [79:0] key_input,
    output wire [63:0] round_key
);

    // Registrador interno de 80 bits que armazena a chave em evolução
    reg [79:0] key_reg;

    // Sinais intermediários para a rotação e substituição
    wire [79:0] rotated_key;
    wire [3:0]  sbox_rotated;

    // ------------------------------------------------------------------
    // SAÍDA: Subchave da rodada atual = 64 bits mais significativos
    // ------------------------------------------------------------------
    assign round_key = key_reg[79:16];

    // ------------------------------------------------------------------
    // INSTÂNCIA DA S-BOX PARA O ESCALONAMENTO
    // A S-Box é aplicada sobre o valor JÁ ROTACIONADO (bits 79:76)
    // ------------------------------------------------------------------
    sbox u_sbox_key (
        .in_nibble (rotated_key[79:76]),
        .out_nibble(sbox_rotated)
    );

    // ------------------------------------------------------------------
    // ROTAÇÃO CÍCLICA DE 61 BITS À ESQUERDA (EQUIVALENTE A 19 À DIREITA)
    // Exemplo: key_reg = [79:0]  ->  rotated_key = [18:0] + [79:19]
    // ------------------------------------------------------------------
    assign rotated_key = {key_reg[18:0], key_reg[79:19]};

    // ------------------------------------------------------------------
    // REGISTRADOR DE CHAVE E LÓGICA DE ATUALIZAÇÃO
    // ------------------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            key_reg <= 80'b0;
        end
        else if (load_key) begin
            // Carrega a chave mestra fornecida pelo testbench
            key_reg <= key_input;
        end
        else if (update_key) begin
            // ----------------------------------------------------------
            // ATUALIZAÇÃO DA CHAVE CONFORME PRESENT-80 (Bogdanov, 2007)
            // 1. Rotação de 61 bits à esquerda (já calculada em rotated_key)
            // 2. Substituição S-Box nos bits 79:76 (já aplicada em sbox_rotated)
            // 3. XOR do round_counter nos bits 19:15 (aplicado aqui)
            // ----------------------------------------------------------
            key_reg <= {sbox_rotated,                     // MSBs substituídos
                        rotated_key[75:20],               // Bits intermediários
                        (rotated_key[19:15] ^ round_counter), // XOR do contador
                        rotated_key[14:0]};               // LSBs mantidos
        end
    end

endmodule