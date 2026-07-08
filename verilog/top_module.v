`timescale 1ns / 1ps

module top_module (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        start,
    input  wire [63:0] plaintext,
    input  wire [79:0] key_input,
    output reg  [63:0] ciphertext,
    output reg         ready
);

    // Registradores de Estado Interno
    reg [63:0] state;
    reg [4:0]  round_counter;
    reg [2:0]  current_state;

    // Sinais de Controle para o Escalonador de Chaves
    reg load_key;
    reg update_key;

    // Definição dos Estados da Máquina de Estados (FSM)
    localparam ST_IDLE        = 3'd0;
    localparam ST_INIT        = 3'd1;
    localparam ST_ADD_KEY     = 3'd2;
    localparam ST_SBOX_PLAYER = 3'd3;
    localparam ST_KEYUPDATE   = 3'd4;
    localparam ST_FINAL_XOR   = 3'd5;

    // Barramentos de Interconexão Combinacional
    wire [63:0] round_key_wire;
    wire [63:0] data_after_xor;
    wire [63:0] data_after_sbox;
    wire [63:0] data_after_player;

    // ==========================================================
    // INSTANCIAÇÃO DO ESCALONADOR DE CHAVES (KEY SCHEDULE)
    // ==========================================================
    key_schedule u_key_sched (
        .clk           (clk),
        .rst_n         (rst_n),
        .load_key      (load_key),
        .update_key    (update_key),
        .round_counter (round_counter),
        .key_input     (key_input),
        .round_key     (round_key_wire)
    );

    // ==========================================================
    // CAMADA 1: ADIÇÃO DE SUBCHAVE (ADD ROUND KEY) - COMBINACIONAL
    // ==========================================================
    assign data_after_xor = state ^ round_key_wire;

    // ==========================================================
    // CAMADA 2: SUBSTITUIÇÃO NÃO LINEAR (16 S-BOXES EM PARALELO)
    // ==========================================================
    genvar i;
    generate
        for (i = 0; i < 16; i = i + 1) begin : sbox_layer
            sbox u_sbox (
                .in_nibble (data_after_xor[4*i+3 : 4*i]),
                .out_nibble(data_after_sbox[4*i+3 : 4*i])
            );
        end
    endgenerate

    // ==========================================================
    // CAMADA 3: PERMUTAÇÃO LINEAR DE BITS (PLAYER) - COMBINACIONAL
    // ==========================================================
    player u_player (
        .in_block  (data_after_sbox),
        .out_block (data_after_player)
    );

    // ==========================================================
    // MÁQUINA DE ESTADOS SÍNCRONA (FSM DE CONTROLE DO ARQUITETURA)
    // ==========================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            current_state <= ST_IDLE;
            state         <= 64'b0;
            round_counter <= 5'd0;
            ready         <= 1'b0;
            load_key      <= 1'b0;
            update_key    <= 1'b0;
            ciphertext    <= 64'b0;
        end
        else begin
            case (current_state)

                // Aguarda o sinal de start para iniciar o processo
                ST_IDLE: begin
                    ready <= 1'b0;
                    if (start) begin
                        round_counter <= 5'd1;        // Inicializa na rodada 1
                        current_state <= ST_INIT;
                    end
                end

                // Amostra o plaintext e sinaliza o carregamento da chave mestra
                ST_INIT: begin
                    state    <= plaintext;
                    load_key <= 1'b1;                 // Habilita a carga no registrador de chave
                    current_state <= ST_ADD_KEY;
                end

                // Período de estabilização da chave carregada
                ST_ADD_KEY: begin
                    load_key   <= 1'b0;               // Desativa o sinal de carga
                    current_state <= ST_SBOX_PLAYER;
                end

                // Atualiza o estado interno com o resultado da rodada (SBox + Permutação)
                ST_SBOX_PLAYER: begin
                    state <= data_after_player;       // Armazena o bloco transformado
                    
                    // Comanda a geração da subchave da próxima rodada
                    if (round_counter <= 5'd31) begin
                        update_key <= 1'b1;           // Pulso para o Key Schedule rotacionar
                    end
                    
                    current_state <= ST_KEYUPDATE;
                end

                // Gerencia o fluxo das iterações (Até 31 rodadas completas)
                ST_KEYUPDATE: begin
                    update_key <= 1'b0;               // Finaliza o pulso de atualização
                    
                    if (round_counter == 5'd31) begin
                        // Se atingiu a 31ª rodada, avança para a mistura final (K32)
                        current_state <= ST_FINAL_XOR;
                    end
                    else begin
                        // Incrementa o contador e retorna para processar a próxima subchave
                        round_counter <= round_counter + 5'd1;
                        current_state <= ST_ADD_KEY;
                    end
                end

                // Executa a etapa de pós-mascaramento (Post-Whitening) com a chave K32
                ST_FINAL_XOR: begin
                    ciphertext <= state ^ round_key_wire;
                    ready      <= 1'b1;               // Estabiliza o sinalizador de conclusão
                    current_state <= ST_IDLE;
                end

                default: current_state <= ST_IDLE;

            endcase
        end
    end

endmodule