`timescale 1ns / 1ps

module tb_top_module;

    // Sinais de estímulo do Testbench
    reg         clk;
    reg         rst_n;
    reg         start;
    reg  [63:0] plaintext;
    reg  [79:0] key_input;

    // Sinais de monitoramento do circuito em teste (DUT)
    wire [63:0] ciphertext;
    wire        ready;

    // Variáveis auxiliares para medição de desempenho
    integer clock_cycles;
    reg     counting;

    // Instanciação do Dispositivo em Teste (DUT)
    top_module dut (
        .clk       (clk),
        .rst_n     (rst_n),
        .start     (start),
        .plaintext (plaintext),
        .key_input (key_input),
        .ciphertext(ciphertext),
        .ready     (ready)
    );

    // Gerador de Clock Principal (Período de 20ns -> Frequência de 50 MHz)
    always begin
        #10 clk = ~clk;
    end

    // Contador de ciclos de clock sob processamento ativo
    always @(posedge clk) begin
        if (start) begin
            clock_cycles <= 0;
            counting     <= 1'b1;
        end else if (ready) begin
            counting     <= 1'b0;
        end else if (counting) begin
            clock_cycles <= clock_cycles + 1;
        end
    end

    // Processo Principal de Estímulos e Verificação
    initial begin
        // Inicialização de Sinais
        clk       = 1'b0;
        rst_n     = 1'b0;
        start     = 1'b0;
        plaintext = 64'b0;
        key_input = 80'b0;
        clock_cycles = 0;
        counting     = 1'b0;

        // Aplicação do Reset Global do Sistema
        #40;
        rst_n = 1'b1;
        #20;

        // ==========================================================
        // VETOR DE TESTE 01: Padrão do Artigo CHES 2007 (Bogdanov)
        // Plaintext: 0000000000000000 | Key: 00000000000000000000
        // Ciphertext Esperado: 5579C1387B228445
        // ==========================================================
        $display("// ======================================================");
        $display("// INICIANDO SIMULAÇÃO: VALIDAÇÃO DA CIFRA PRESENT-80   ");
        $display("// ======================================================");
        
        plaintext = 64'h0000000000000000;
        key_input = 80'h00000000000000000000;
        
        $display("[INPUT] Plaintext: %h", plaintext);
        $display("[INPUT] Key:       %h", key_input);
        
        // Pulso de inicialização da máquina de estados
        @(posedge clk);
        #1 start = 1'b1;
        @(posedge clk);
        #1 start = 1'b0;

        // Aguarda o término do processamento das 31 rodadas
        @(posedge ready);
        #1; // Pequeno delay para estabilização das saídas regidas por registradores
        
        $display("[OUTPUT] Ciphertext Obtido:   %h", ciphertext);
        $display("[OUTPUT] Ciphertext Esperado: 5579c1387b228445");
        
        if (ciphertext == 64'h5579C1387B228445) begin
            $display("[RESULTADO] SUCESSO: O circuito passou na verificação funcional!");
        end else begin
            $display("[RESULTADO] FALHA: O resultado diverge do artigo seminal.");
        end
        $display("[DESEMPENHO] Latência Total de Execução: %d ciclos de clock.", clock_cycles);
        $display("// ======================================================\n");

        // Fim da simulação
        #100;
        $finish;
    end

endmodule