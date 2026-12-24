"
I write rows of texts below each other, for a report. The columns are as wide as they must be. The last one is text of any length.

	String streamContents: [ :stream |
		(DsTextTable titles: #( 'stage' 'reads' ) rows: #( #( '1' 'a file' ) )) printTableOn: stream ]
"
Class {
	#name : 'DsTextTable',
	#superclass : 'Object',
	#instVars : [
		'rows'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'instance creation' }
DsTextTable class >> titles: anArray rows: aCollection [
	"The rows are arrays of as many texts as there are titles."

	^ self new
		  setRows: { anArray } , aCollection;
		  yourself
]

{ #category : 'printing' }
DsTextTable >> printTableOn: aStream [

	| widths |
	widths := (1 to: rows first size) collect: [ :column | (rows collect: [ :row | (row at: column) size ]) max ].
	rows do: [ :row |
			row allButLast doWithIndex: [ :cell :column |
					aStream
						nextPutAll: (cell padLeftTo: (widths at: column));
						nextPutAll: '  ' ].
			aStream
				nextPutAll: row last;
				cr ]
]

{ #category : 'initialization' }
DsTextTable >> setRows: anArray [

	rows := anArray
]
