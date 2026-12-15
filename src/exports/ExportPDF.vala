/*
* Copyright (c) 2020-2026 (https://github.com/phase1geo/Outliner)
*
* This program is free software; you can redistribute it and/or
* modify it under the terms of the GNU General Public
* License as published by the Free Software Foundation; either
* version 2 of the License, or (at your option) any later version.
*
* This program is distributed in the hope that it will be useful,
* but WITHOUT ANY WARRANTY; without even the implied warranty of
* MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
* General Public License for more details.
*
* You should have received a copy of the GNU General Public
* License along with this program; if not, write to the
* Free Software Foundation, Inc., 51 Franklin Street, Fifth Floor,
* Boston, MA 02110-1301 USA
*
* Authored by: Trevor Williams <phase1geo@gmail.com>
*/

using Cairo;

public class ExportPDF : Export {

  // Vertical extent of something that should not be split across pages
  private struct Block {
    double top;
    double bottom;
  }

  //-------------------------------------------------------------
  // Constructor
  public ExportPDF() {
    base( "pdf", _( "PDF" ), {".pdf"}, true, false, false );
  }

  //-------------------------------------------------------------
  // Exports the outline to PDF format
  public override bool export( string fname, OutlineTable table ) {

    // Get the width and height of the page
    double page_width  = 8.5 * 72;
    double page_height = 11  * 72;
    double margin      = 0.5 * 72;

    double print_width  = page_width  - (2 * margin);
    double print_height = page_height - (2 * margin);

    // Create the drawing surface
    var surface = new PdfSurface( fname, page_width, page_height );
    var context = new Context( surface );

    // Scale to fit the width only.  Extra height flows onto more pages.
    double sf = print_width / table.get_width();

    // Create the draw options
    var draw_options = new NodeDrawOptions();
    draw_options.show_modes     = false;
    draw_options.show_note_icon = false;
    draw_options.show_note_bg   = false;
    draw_options.show_note_ol   = true;
    draw_options.show_expander  = table.list_type == NodeListType.NONE;
    draw_options.use_theme      = true;

    // Calculate where each page starts and ends (in document coordinates)
    double capacity = print_height / sf;
    var    starts   = new Array<double?>();
    var    ends     = new Array<double?>();
    paginate( table, capacity, starts, ends );

    // Draw each page
    for( int i=0; i<starts.length; i++ ) {

      double start  = starts.index( i );
      double height = ends.index( i ) - start;

      context.save();

      // Clip to the part of the document which belongs on this page
      context.rectangle( margin, margin, print_width, (height * sf) );
      context.clip();

      // Move the start of this page to the top margin
      context.translate( margin, margin );
      context.scale( sf, sf );
      context.translate( 0, (0 - start) );

      table.print_all( context, true, table.get_theme(), draw_options );

      context.restore();
      context.show_page();

    }

    // Make sure that the file is completely written
    surface.finish();

    return( surface.status() == Cairo.Status.SUCCESS );

  }

  //-------------------------------------------------------------
  // Returns the list of unsplittable blocks, ordered top to bottom
  private Array<Block?> get_blocks( OutlineTable table ) {

    var blocks = new Array<Block?>();

    if( table.title != null ) {
      add_text_blocks( blocks, table.title, table.title.posy );
    }

    var node = table.root_node.get_next_node();

    while( node != null ) {
      if( !node.hidden ) {
        // The first line includes the padding above it (and the row icons)
        add_text_blocks( blocks, node.name, node.y );
        if( !node.hide_note ) {
          add_text_blocks( blocks, node.note, node.note.posy );
        }
      }
      node = node.get_next_node();
    }

    return( blocks );

  }

  //-------------------------------------------------------------
  // Adds one block for each line of the given text item
  private void add_text_blocks( Array<Block?> blocks, CanvasText ct, double first_top ) {

    var first = true;

    ct.foreach_line( (top, bottom) => {
      Block block = { (first ? first_top : top), bottom };
      blocks.append_val( block );
      first = false;
    });

  }

  //-------------------------------------------------------------
  // Fills in the start and end position of every page
  private void paginate( OutlineTable table, double capacity, Array<double?> starts, Array<double?> ends ) {

    var    blocks = get_blocks( table );
    double start  = 0;
    double last   = 0;

    for( int i=0; i<blocks.length; i++ ) {

      var block = blocks.index( i );

      // If this line does not fit, begin a new page at the top of it
      if( ((block.bottom - start) > capacity) && (block.top > start) ) {
        starts.append_val( start );
        ends.append_val( double.min( block.top, (start + capacity) ) );
        start = block.top;
      }

      // Handle the unlikely case of a single line taller than a page
      while( (block.bottom - start) > capacity ) {
        starts.append_val( start );
        ends.append_val( start + capacity );
        start += capacity;
      }

      last = block.bottom;

    }

    // Add the final page, leaving a little room for the bottom outline
    starts.append_val( start );
    ends.append_val( double.min( (last + 10), (start + capacity) ) );

  }

}
