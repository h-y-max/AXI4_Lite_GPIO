module AXI4_Lite_gpio
      #(parameter ADDR_WIDTH=32,
        parameter DATA_WIDTH=32
      )(input AXI_CLK,   
        input AXI_RESETn,
        input [ADDR_WIDTH-1:0] aw_addr,
        input aw_valid,
        output aw_ready,
        input [DATA_WIDTH-1:0] w_data,
        input [DATA_WIDTH/8-1:0] w_strb,
        input w_valid,
        output w_ready,
        output [1:0] b_resp,
        output b_valid,
        input b_ready,
        input [ADDR_WIDTH-1:0] ar_addr,
        input ar_valid,
        output ar_ready,
        output [DATA_WIDTH-1:0] r_data,
        output [1:0] r_resp,
        output r_valid,
        input r_ready,
        input [7:0] gpio_in,
        output [7:0] gpio_out,
        output [7:0] gpio_oe,
        output IRQ
   );
        wire core_wr_en;
        wire [ADDR_WIDTH-1:0] core_wr_addr;
        wire [DATA_WIDTH-1:0] core_wr_data;
        wire [DATA_WIDTH/8-1:0] core_wr_strb;
        wire [1:0] core_wr_resp;
        
        wire core_rd_en;
        wire [ADDR_WIDTH-1:0] core_rd_addr;
        wire [DATA_WIDTH-1:0] core_rd_data;
        wire [1:0] core_rd_resp;
        
        reg sync_rst0;
        reg sync_rst1;
        wire axi_sync_reset_n;
        
    always@(posedge AXI_CLK or negedge AXI_RESETn)
      if(!AXI_RESETn)begin
         sync_rst0<=1'd0;
         sync_rst1<=1'd0;
      end
      else begin
         sync_rst0<=1'd1;
         sync_rst1<=sync_rst0;
      end
  
  assign axi_sync_reset_n=sync_rst1;
  
  AXI4_Lite_Slave #(
     .ADDR_WIDTH(ADDR_WIDTH),
     .DATA_WIDTH(DATA_WIDTH)
    )  
     AXI4_Lite_Slave_inst(
      .AXI_CLK(AXI_CLK),
      .AXI_RESETn(axi_sync_reset_n),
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
      .r_resp(r_resp),
      .r_data(r_data),
      .r_valid(r_valid),
      .r_ready(r_ready),
      .core_wr_en(core_wr_en),
      .core_wr_addr(core_wr_addr),
      .core_wr_data(core_wr_data),
      .core_wr_strb(core_wr_strb), 
      .core_wr_resp(core_wr_resp),
      .core_rd_en(core_rd_en),
      .core_rd_addr(core_rd_addr),
      .core_rd_data(core_rd_data),
      .core_rd_resp(core_rd_resp)
  );
  
  gpio_core #(
      .data_width(DATA_WIDTH)
      )
     gpio_core_inst(
        .CLK(AXI_CLK),
        .reset_n(axi_sync_reset_n),
        .wr_en(core_wr_en),
        .wr_addr(core_wr_addr),
        .wr_data(core_wr_data),
        .wr_strb(core_wr_strb),
        .wr_resp(core_wr_resp),
        .rd_en(core_rd_en),
        .rd_addr(core_rd_addr),
        .rd_data(core_rd_data),
        .rd_resp(core_rd_resp),
        .gpio_in(gpio_in),
        .gpio_out(gpio_out),
        .gpio_oe(gpio_oe),
        .IRQ(IRQ)
  );
endmodule
