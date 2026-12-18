`timescale 1ns/1ps
module AXI4_Lite_gpio_tb();
//RESP TYPE
    localparam OKAY = 2'b00;
    localparam SLVERR = 2'b10;
//REG TYPE
    localparam ADDR_DIR = 32'h00;
    localparam ADDR_OUT = 32'h04;
    localparam ADDR_IN = 32'h08;   // 只读
    localparam ADDR_IE = 32'h0C;
    localparam ADDR_STATUS = 32'h10;   // W1C
    localparam ADDR_TYPE = 32'h14;   // 只写字节0
    localparam ADDR_POL = 32'h18;
    localparam ADDR_BOTH = 32'h1C;

    reg AXI_CLK;
    reg AXI_RESETn;
    reg [31:0] aw_addr;  
    reg aw_valid; 
    wire aw_ready;
    reg [31:0] w_data;   
    reg [3:0] w_strb; 
    reg w_valid; 
    wire w_ready;
    wire [1:0] b_resp;   
    wire b_valid;  
    reg b_ready;
    reg [31:0] ar_addr;  
    reg ar_valid;  
    wire ar_ready;
    wire [31:0] r_data;   
    wire [1:0] r_resp; 
    wire r_valid; 
    reg r_ready;
    reg [7:0] gpio_in;
    wire [7:0] gpio_out;
    wire [7:0] gpio_oe;
    wire IRQ;

// 参考模型：8 个寄存器
    reg [31:0] model_regs [0:7];

    AXI4_Lite_gpio AXI_Lite_gpio_inst(
        .AXI_CLK(AXI_CLK), 
        .AXI_RESETn(AXI_RESETn),
        .aw_addr(aw_addr), 
        .aw_valid(aw_valid), 
        .aw_ready(aw_ready),
        .w_data(w_data), 
        .w_strb(w_strb), 
        .w_valid(w_valid), 
        .w_ready(w_ready),
        .b_resp(b_resp), 
        .b_valid(b_valid), 
        .b_ready(b_ready),
        .ar_addr(ar_addr), 
        .ar_valid(ar_valid), 
        .ar_ready(ar_ready),
        .r_data(r_data), 
        .r_resp(r_resp), 
        .r_valid(r_valid), 
        .r_ready(r_ready),
        .gpio_in(gpio_in), 
        .gpio_out(gpio_out), 
        .gpio_oe(gpio_oe),
        .IRQ(IRQ)
    );

    initial AXI_CLK = 0;
    always #10 AXI_CLK = ~AXI_CLK;

    // 期望值工具 
    function wr_expects_err(input [31:0] addr);
        wr_expects_err = (addr[1:0]!=2'b00) || (addr[31:5]!=27'h0) || (addr[4:2]==3'b010);
    endfunction
    
    function rd_expects_err(input [31:0] addr);
        rd_expects_err = (addr[1:0]!=2'b00) || (addr[31:5]!=27'h0);
    endfunction
    
    function [31:0] strb_expand(input [3:0] s);
        strb_expand = {{8{s[3]}},{8{s[2]}},{8{s[1]}},{8{s[0]}}};
    endfunction
    // 模型记账（仅在 OKAY 写时调用）
    task model_wr_update(input [31:0] addr, input [31:0] data, input [3:0] strb);
        reg [31:0] m;
        reg [31:0] msk;
        begin
            case(addr[4:2])
                3'b000:
                   begin
                     msk = strb_expand(strb);
                     m = model_regs[addr[4:2]];
                     model_regs[addr[4:2]] = (m & ~msk) | (data & msk);
                   end
                3'b001:
                   begin
                     msk = strb_expand(strb);
                     m = model_regs[addr[4:2]];
                     model_regs[addr[4:2]] = (m & ~msk) | (data & msk);
                   end
                3'b011:
                   begin
                     msk = strb_expand(strb);
                     m = model_regs[addr[4:2]];
                     model_regs[addr[4:2]] = (m & ~msk) | (data & msk);
                   end
                3'b100: // W1C，仅 strb[0] 有效
                   begin   
                      if(strb[0]) 
                        model_regs[4][7:0] = model_regs[4][7:0] & ~data[7:0];
                   end
                3'b101: // 只写字节0
                   begin  
                     if(strb[0]) 
                        model_regs[addr[4:2]][7:0] = data[7:0];
                   end
                3'b110: // 只写字节0
                   begin  
                     if(strb[0]) 
                        model_regs[addr[4:2]][7:0] = data[7:0];
                   end
                3'b111: // 只写字节0
                   begin  
                     if(strb[0]) 
                        model_regs[addr[4:2]][7:0] = data[7:0];
                   end
               default: ;
            endcase
        end
    endtask

    // 写事务
    task axi_write(input [31:0] addr, input [31:0] data, input [3:0] strb, input exp_err, input w_first);
        begin
            if(w_first)begin
                @(posedge AXI_CLK);
                w_data<=data; 
                w_strb<=strb; 
                w_valid<=1;
                @(posedge AXI_CLK);
                w_valid<=0;
                @(posedge AXI_CLK);
                aw_addr<=addr; 
                aw_valid<=1;
                @(posedge AXI_CLK);
                aw_valid<=0;
            end
            else begin
                @(posedge AXI_CLK);
                aw_addr<=addr; 
                aw_valid<=1;
                w_data<=data; 
                w_strb<=strb; 
                w_valid<=1;
                @(posedge AXI_CLK);
                aw_valid<=0; 
                w_valid<=0;
            end
            begin:wait_b
                forever begin
                    @(posedge AXI_CLK); 
                    #1;
                    if(b_valid===1'b1)disable wait_b;
                end
            end
            if(exp_err)begin
                if(b_resp !== SLVERR)begin
                    $display("FAIL: write %h expect SLVERR, got %b", addr, b_resp); 
                    $finish;
                end
            end
            else begin
                if(b_resp !== OKAY)begin
                    $display("FAIL: write %h expect OKAY, got %b", addr, b_resp); 
                    $finish;
                end
                model_wr_update(addr, data, strb);
            end
        end
    endtask

    // 读事务
    task axi_read(input [31:0] addr, input exp_err, output [31:0] data, output [1:0] resp);
        reg [31:0] exp;
        begin
            @(posedge AXI_CLK);
            ar_addr<=addr; 
            ar_valid<=1;
            @(posedge AXI_CLK);
            ar_valid<=0;
            begin:wait_r
                forever begin
                    @(posedge AXI_CLK); 
                    #1;
                    if(r_valid===1'b1)disable wait_r;
                end
            end
            data=r_data; 
            resp=r_resp;
            if(exp_err)begin
                if(r_resp !== SLVERR)begin
                    $display("FAIL: read %h expect SLVERR, got %b", addr, r_resp); 
                    $finish;
                end
            end
            else begin
                if(r_resp !== OKAY)begin
                    $display("FAIL: read %h expect OKAY, got %b", addr, r_resp); 
                    $finish;
                end
                exp=(addr[4:2]==3'b010)?{24'h0,gpio_in}:model_regs[addr[4:2]];
                if(r_data !== exp)begin
                    $display("FAIL: read %h got %h, exp %h", addr, r_data, exp); $finish;
                end
            end
        end
    endtask

    // 不归模型管的裸读
    task axi_read_raw(input [31:0] addr, output [31:0] data, output [1:0] resp);
        begin
            @(posedge AXI_CLK);
            ar_addr<=addr; 
            ar_valid<=1;
            @(posedge AXI_CLK);
            ar_valid<=0;
            begin:wait_r2
                forever begin
                    @(posedge AXI_CLK); 
                    #1;
                    if(r_valid===1'b1)disable wait_r2;
                end
            end
            data=r_data;
            resp=r_resp;
        end
    endtask
    // 剧本 
    integer i;
    reg [31:0] rdata;
    reg [31:0] addr; 
    reg [1:0] rresp;

    initial begin
        aw_valid=0; 
        w_valid=0; 
        ar_valid=0; 
        b_ready=0; 
        r_ready=0;
        aw_addr=0; 
        w_data=0; 
        w_strb=0; 
        ar_addr=0; 
        gpio_in=8'h00;
        for(i=0;i<8;i=i+1) 
            model_regs[i]=32'h0;
        AXI_RESETn=0;
        repeat(5)@(posedge AXI_CLK);
        AXI_RESETn<=1;
        repeat(5)@(posedge AXI_CLK);          // 等顶层内部同步释放链
        b_ready<=1; 
        r_ready<=1;
        
        //TP1：复位初态
        for(i=0;i<8;i=i+1) 
           axi_read(i<<2,0,rdata,rresp);
        #1;
        if(gpio_out!==8'h00 || gpio_oe!==8'h00 || IRQ!==1'b0)begin
            $display("FAIL: gpio_out/gpio_oe/IRQ should be 0 after reset"); 
            $finish;
        end
        $display("TP1 PASSED: reset state OK");

        //TP2：基本写读 + 引脚反映
        axi_write(ADDR_DIR,32'h0000_00A5,4'b1111,0,0);
        axi_write(ADDR_OUT,32'h0000_003C,4'b1111,0,0);
        axi_read(ADDR_DIR,0,rdata,rresp);
        axi_read(ADDR_OUT,0,rdata,rresp);
        #1;
        if(gpio_oe!==8'hA5 || gpio_out!==8'h3C) begin
            $display("FAIL: pins mismatch, oe=%h out=%h",gpio_oe,gpio_out); 
            $finish;
        end
        $display("TP2 PASSED: reg write/read + pins OK");

        //TP3：字节选通
        axi_write(ADDR_OUT,32'hAABB_CCDD,4'b0101,0,0);
        axi_read (ADDR_OUT,0,rdata,rresp);
        $display("TP3 PASSED: write strobes OK");

        //TP4：错误响应 + 无副作用
        axi_write(32'h02,32'h1,4'b1111,1,0);   // 非对齐写
        axi_write(32'h20,32'h1,4'b1111,1,0);   // 越界写
        axi_write(ADDR_IN,32'hFFFF_FFFF,4'b1111,1,0);  // 写只读
        axi_read (32'h02,1,rdata,rresp);              // 非对齐读
        axi_read (32'h20,1,rdata,rresp);              // 越界读
        axi_read (ADDR_DIR,0,rdata,rresp);            // 无副作用
        axi_read (ADDR_OUT,0,rdata,rresp);
        $display("TP4 PASSED: SLVERR responses + no side effect");

        //TP5：W 先于 AW
        axi_write(ADDR_OUT,32'h0000_005A,4'b1111,0,1);
        axi_read (ADDR_OUT,0,rdata,rresp);
        $display("TP5 PASSED: W-before-AW order OK");

        // TP6：gpio_in 读回
        gpio_in = 8'h5A; 
        repeat(5)@(posedge AXI_CLK);
        axi_read(ADDR_IN,0,rdata,rresp);
        gpio_in = 8'hC3; 
        repeat(5)@(posedge AXI_CLK);
        axi_read(ADDR_IN,0,rdata,rresp);
        gpio_in = 8'h00; 
        repeat(5)@(posedge AXI_CLK);
        $display("TP6 PASSED: gpio_in readback OK");

 // TP7：电平中断全流程 + IRQ 引脚
     // 清场：TP6 的电平漫游会在 status 里留下与 ie 无关的闩锁残留，先 W1C 全清
        axi_write(ADDR_STATUS,32'hFF,4'b0001,0,0);   // W1C 全清
        axi_read(ADDR_STATUS,0,rdata,rresp);          // 双方归零，模型同步
        axi_write(ADDR_IE,32'h1,4'b1111,0,0);
        axi_write(ADDR_TYPE,32'h0,4'b1111,0,0);
        axi_write(ADDR_POL,32'h0,4'b1111,0,0);
        gpio_in = 8'h01; 
        repeat(4)@(posedge AXI_CLK);
        if(IRQ!==1'b1)begin
            $display("FAIL: IRQ should be 1 after level trigger"); 
            $finish;
        end
        axi_read_raw(ADDR_STATUS, rdata, rresp);
        if(rresp!==OKAY || rdata!==32'h0000_0001)begin     // 清场后可全等，更强
            $display("FAIL: status should be exactly 1 after trigger"); 
            $finish;
        end
        gpio_in = 8'h00; 
        repeat(4)@(posedge AXI_CLK);
        if(IRQ!==1'b1)begin
            $display("FAIL: IRQ should hold while status pending"); 
            $finish;
        end
        axi_read_raw(ADDR_STATUS, rdata, rresp);
        if(rdata!==32'h0000_0001)begin
            $display("FAIL: status should hold after input deassert"); 
            $finish;
        end
        axi_write(ADDR_STATUS,32'h1,4'b0001,0,0);        // W1C 清 bit0
        repeat(2)@(posedge AXI_CLK);
        if(IRQ!==1'b0)begin
            $display("FAIL: IRQ should drop after W1C"); 
            $finish;
        end
        axi_read(ADDR_STATUS,0,rdata,rresp);             // 全 0，模型对账通过
        $display("TP7 PASSED: level IRQ + W1C + IRQ pin OK");
        
        // TP8：只写字节0 的寄存器
        axi_write(ADDR_TYPE,32'h1234_5678,4'b1111,0,0);
        axi_read (ADDR_TYPE,0,rdata,rresp);
        $display("TP8 PASSED: byte0-only register OK");

       // TP9：随机压力
        for(i=0;i<200;i=i+1)begin
            if(({$random}&3)==0)begin
                if(({$random}%10)<9) 
                    addr=(({$random}%8)<<2);
                else                 
                    addr=(({$random}%8)<<2) | 32'h2;
                if(addr==ADDR_STATUS) 
                    addr = ADDR_DIR;    
                axi_write(addr,{$random},{$random},wr_expects_err(addr),0);
            end
            else begin
                if(({$random}%10)<9) 
                      addr = (({$random}%8)<<2);
                else                 
                      addr = 32'h20;
                if(addr==ADDR_STATUS)  
                      addr = ADDR_DIR;      
                axi_read(addr, rd_expects_err(addr), rdata, rresp);
            end
        end
        $display("TP9 PASSED: random stress 200 ops OK");

        $display("ALL TEST POINTS PASSED");
        $finish;
    end
    // 看门狗
    initial begin
        #200_000;
        $display("FAIL: TIMEOUT!");
        $finish;
    end

endmodule
