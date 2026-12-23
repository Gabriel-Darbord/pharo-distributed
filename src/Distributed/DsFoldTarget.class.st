"
I hold the value made so far, for DsFold.
"
Class {
	#name : 'DsFoldTarget',
	#superclass : 'DsTarget',
	#instVars : [
		'value',
		'isEmpty'
	],
	#category : 'Distributed-Steps',
	#package : 'Distributed',
	#tag : 'Steps'
}

{ #category : 'accessing' }
DsFoldTarget >> adder [

	| function |
	function := output adding.
	^ [ :each |
		  value := isEmpty
			           ifTrue: [ each ]
			           ifFalse: [ function value: value value: each ].
		  isEmpty := false ]
]

{ #category : 'operations' }
DsFoldTarget >> finish [

	run counters rowsWritten: isEmpty not asBit.
	^ isEmpty
		  ifTrue: [ #(  ) ]
		  ifFalse: [ { value } ]
]

{ #category : 'operations' }
DsFoldTarget >> open [
	"The zero is shared by the tasks of a worker, and a block may change the value it gets: each task has its own copy."

	isEmpty := output hasZero not.
	value := output zero copy
]
