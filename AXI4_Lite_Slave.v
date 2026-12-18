module AXI4_Lite_Slave
     #(parameter ADDR_WIDTH=32,
       parameter DATA_WIDTH=32
     )(input AXI_CLK,
       input AXI_RESETn,
//AW  
       input [ADDR_WIDTH-1:0] aw_addr,
       input aw_valid,
       output aw_ready,
//W
       input [DATA_WIDTH-1:0] w_data,
       input [DATA_WIDTH/8-1:0] w_strb,
       input w_valid,
       output w_ready,
//B
       output [1:0] b_resp,
       output b_valid,
       input b_ready,
//AR
       input [ADDR_WIDTH-1:0] ar_addr,
       input ar_valid,
       output ar_ready,
//R
       output [DATA_WIDTH-1:0] r_data,
       output [1:0] r_resp,
       output r_valid,
       input r_ready,
//Core
       output core_wr_en,
       output [ADDR_WIDTH-1:0] core_wr_addr,
       output [DATA_WIDTH-1:0] core_wr_data,
       output [DATA_WIDTH/8-1:0] core_wr_strb,
       input [1:0] core_wr_resp,
       
       output core_rd_en,
       output [ADDR_WIDTH-1:0] core_rd_addr,
       input [DATA_WIDTH-1:0] core_rd_data,
       input [1:0] core_rd_resp
   );
       localparam W_FIFO_WIDTH=DATA_WIDTH + DATA_WIDTH/8;
       localparam R_FIFO_WIDTH=DATA_WIDTH + 2;
//aw  
       wire aw_full;
       wire aw_empty;
       wire [ADDR_WIDTH-1:0] aw_rdata;
//w
       wire w_full;
       wire w_empty;
       wire [W_FIFO_WIDTH-1:0] w_rdata;
       wire [W_FIFO_WIDTH-1:0] w_wrdata;
//b
       wire b_full;
       wire b_empty;
       wire [1:0] b_rdata;
//ar
       wire ar_full;
       wire ar_empty;
       wire [ADDR_WIDTH-1:0] ar_rdata;
//r
       wire r_full;
       wire r_empty;
       wire [R_FIFO_WIDTH-1:0] r_rdata;
       wire [R_FIFO_WIDTH-1:0] r_wrdata;
//exec
       wire write_exec;
       wire read_exec;
    
    assign w_wrdata={w_strb,w_data};
    assign r_wrdata={core_rd_data,core_rd_resp}; 
    
    assign write_exec=!aw_empty && !w_empty && !b_full;
    assign read_exec=!ar_empty && !r_full;
    
    assign core_wr_en=write_exec;
    assign core_wr_addr=aw_rdata;
    assign core_wr_data=w_rdata[DATA_WIDTH-1:0];
    assign core_wr_strb=w_rdata[W_FIFO_WIDTH-1:DATA_WIDTH];
    
    assign core_rd_en=read_exec;
    assign core_rd_addr=ar_rdata;
//Œ’ ÷–≈∫≈   
    assign aw_ready=!aw_full;
    assign w_ready=!w_full;
    assign b_valid=!b_empty;
    assign b_resp=b_rdata;
    assign ar_ready=!ar_full;
    assign r_valid=!r_empty;
    assign r_resp=r_rdata[1:0];
    assign r_data=r_rdata[R_FIFO_WIDTH-1:2];
//AW FIFO 
  sync_fifo #(
      .data_width(ADDR_WIDTH),
      .depth(2)
       )  
    aw_sync_fifo(
      .CLK(AXI_CLK),
      .reset_n(AXI_RESETn),
      .wr_en(aw_valid && aw_ready),
      .wr_data(aw_addr),
      .full(aw_full),
      .rd_en(write_exec),
      .rd_data(aw_rdata),
      .empty(aw_empty)
    );
//W FIFO
  sync_fifo #(
      .data_width(W_FIFO_WIDTH),
      .depth(2)
      )
    w_sync_fifo(
      .CLK(AXI_CLK),
      .reset_n(AXI_RESETn),
      .wr_en(w_valid && w_ready),
      .wr_data(w_wrdata),
      .full(w_full),
      .rd_en(write_exec),
      .rd_data(w_rdata),
      .empty(w_empty)
    );
//B FIFO
  sync_fifo #(
      .data_width(2),
      .depth(2)
      )
    b_sync_fifo(
      .CLK(AXI_CLK),
      .reset_n(AXI_RESETn),
      .wr_en(write_exec),
      .wr_data(core_wr_resp),
      .full(b_full),
      .rd_en(b_valid && b_ready),
      .rd_data(b_rdata),
      .empty(b_empty)
    );
//AR
  sync_fifo #(
      .data_width(ADDR_WIDTH),
      .depth(2)
      )
    ar_sync_fifo(
      .CLK(AXI_CLK),
      .reset_n(AXI_RESETn),
      .wr_en(ar_valid && ar_ready),
      .wr_data(ar_addr),
      .full(ar_full),
      .rd_en(read_exec),
      .rd_data(ar_rdata),
      .empty(ar_empty)
    );
//R
  sync_fifo #(
      .data_width(R_FIFO_WIDTH),
      .depth(2)
      )
    r_sync_fifo(
      .CLK(AXI_CLK),
      .reset_n(AXI_RESETn),
      .wr_en(read_exec),
      .wr_data(r_wrdata),
      .full(r_full),
      .rd_en(r_ready && r_valid),
      .rd_data(r_rdata),
      .empty(r_empty)
    );   
endmodule
