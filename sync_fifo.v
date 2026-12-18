module sync_fifo
      #(parameter data_width=32,
        parameter depth=2,
        parameter ptr_width=$clog2(depth)+1'd1
      )(input CLK,
        input reset_n,
        input wr_en,
        input rd_en,
        input [data_width-1:0] wr_data,
        output [data_width-1:0] rd_data,
        output full,
        output empty
     );
        
        reg [data_width-1:0] mem [0:depth-1];
        reg [ptr_width-1:0] wp;
        reg [ptr_width-1:0] rp;
   
   assign empty=(wp==rp);
   assign full=(wp[ptr_width-1]==~rp[ptr_width-1]) && (wp[ptr_width-2:0]==rp[ptr_width-2:0]);
   assign rd_data=mem[rp[ptr_width-2:0]];
//Ð´Âß¼­
   always@(posedge CLK or negedge reset_n)
       if(!reset_n)
          wp<={ptr_width{1'b0}};
       else if(wr_en && !full)begin
          wp<=wp+1'd1;
          mem[wp[ptr_width-2:0]]<=wr_data;
       end
//¶ÁÂß¼­
   always@(posedge CLK or negedge reset_n)
       if(!reset_n)
          rp<={ptr_width{1'b0}};
       else if(rd_en && !empty)
          rp<=rp+1'd1;
                  
endmodule
