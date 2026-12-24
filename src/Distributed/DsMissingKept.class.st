"
I tell that a kept partition is not there any more. The job computes it again. The user never sees me.
"
Class {
	#name : 'DsMissingKept',
	#superclass : 'DsError',
	#instVars : [
		'id',
		'index',
		'holder'
	],
	#category : 'Distributed-Errors',
	#package : 'Distributed',
	#tag : 'Errors'
}

{ #category : 'accessing' }
DsMissingKept >> distributedDetails [

	^ {
		  #missingKept.
		  id.
		  index.
		  holder }
]

{ #category : 'accessing' }
DsMissingKept >> part: aMemoryPart [

	id := aMemoryPart id.
	index := aMemoryPart index.
	holder := aMemoryPart holder.
	self messageText: ('The partition {1} that {2} kept is not there any more' format: {
				 index.
				 holder second })
]
