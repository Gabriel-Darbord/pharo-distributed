"
I count what one task did. The counters of the tasks of a stage are added.

	DsCounters new + DsCounters new
"
Class {
	#name : 'DsCounters',
	#superclass : 'Object',
	#instVars : [
		'rowsRead',
		'rowsWritten',
		'bytesRead',
		'bytesWritten',
		'bytesSpilled',
		'milliseconds',
		'memory'
	],
	#category : 'Distributed-Jobs',
	#package : 'Distributed',
	#tag : 'Jobs'
}

{ #category : 'arithmetic' }
DsCounters >> + aCounters [
	"The counts are added. Of the two memories the larger one is kept."

	| sum |
	sum := self class new.
	sum
		rowsRead: rowsRead + aCounters rowsRead;
		rowsWritten: rowsWritten + aCounters rowsWritten;
		bytesRead: bytesRead + aCounters bytesRead;
		bytesWritten: bytesWritten + aCounters bytesWritten;
		bytesSpilled: bytesSpilled + aCounters bytesSpilled;
		milliseconds: milliseconds + aCounters milliseconds;
		memory: (memory max: aCounters memory).
	^ sum
]

{ #category : 'adding' }
DsCounters >> addBytesRead: anInteger [

	bytesRead := bytesRead + anInteger
]

{ #category : 'adding' }
DsCounters >> addBytesSpilled: anInteger [

	bytesSpilled := bytesSpilled + anInteger
]

{ #category : 'adding' }
DsCounters >> addBytesWritten: anInteger [

	bytesWritten := bytesWritten + anInteger
]

{ #category : 'adding' }
DsCounters >> addRowsRead: anInteger [

	rowsRead := rowsRead + anInteger
]

{ #category : 'accessing' }
DsCounters >> bytesRead [

	^ bytesRead
]

{ #category : 'accessing' }
DsCounters >> bytesRead: anInteger [

	bytesRead := anInteger
]

{ #category : 'accessing' }
DsCounters >> bytesSpilled [

	^ bytesSpilled
]

{ #category : 'accessing' }
DsCounters >> bytesSpilled: anInteger [

	bytesSpilled := anInteger
]

{ #category : 'accessing' }
DsCounters >> bytesWritten [

	^ bytesWritten
]

{ #category : 'accessing' }
DsCounters >> bytesWritten: anInteger [

	bytesWritten := anInteger
]

{ #category : 'initialization' }
DsCounters >> initialize [

	super initialize.
	rowsRead := 0.
	rowsWritten := 0.
	bytesRead := 0.
	bytesWritten := 0.
	bytesSpilled := 0.
	milliseconds := 0.
	memory := 0
]

{ #category : 'accessing' }
DsCounters >> memory [
	"The bytes that the objects of the worker took at most, as far as I saw."

	^ memory
]

{ #category : 'accessing' }
DsCounters >> memory: bytes [

	memory := bytes
]

{ #category : 'accessing' }
DsCounters >> milliseconds [

	^ milliseconds
]

{ #category : 'accessing' }
DsCounters >> milliseconds: anInteger [

	milliseconds := anInteger
]

{ #category : 'accessing' }
DsCounters >> rowsRead [

	^ rowsRead
]

{ #category : 'accessing' }
DsCounters >> rowsRead: anInteger [

	rowsRead := anInteger
]

{ #category : 'accessing' }
DsCounters >> rowsWritten [

	^ rowsWritten
]

{ #category : 'accessing' }
DsCounters >> rowsWritten: anInteger [

	rowsWritten := anInteger
]
